"""Setup's automatic recovery: each stage checks what it needs, a stage that
fails is tried again, a second failure clears what it made and goes back a
stage, and two more failures stop with the problem shown as before."""

import contextlib
import os
import shutil
import tempfile
import threading
import time
import unittest

from winmode import setup


@contextlib.contextmanager
def online_as(answers):
    """setup.online() answering from a list (the last answer repeats), with
    the offline wait looking again at once."""
    answers = list(answers)
    saved = setup.online, setup.OFFLINE_POLL

    def online():
        return answers.pop(0) if len(answers) > 1 else answers[0]
    setup.online, setup.OFFLINE_POLL = online, 0.01
    try:
        yield
    finally:
        setup.online, setup.OFFLINE_POLL = saved


class Svc:
    def __init__(self, rec=None):
        self.cfg = {"domain": "prismos-windows", "account": "prism", "share_root": "/nonexistent-share"}
        self.state = {"setup": rec or {"running": True, "options": {"office": False}, "licence": {"source": "none"},
                                       "stages": {}, "done": []}}

    def save_state(self):
        pass

    def notify(self):
        pass

    def new_guest_password(self):
        return "Pw" * 12 + "a7Q"


class Moves(unittest.TestCase):
    def test_retry_then_back_then_stop(self):
        move, r = setup.next_move(None, "install")
        self.assertEqual(move, "retry")
        move, r = setup.next_move(r, "install")
        self.assertEqual(move, "back")
        self.assertEqual(r["back"], "media")
        # Going back: one more try, then stop.
        move, r = setup.next_move(r, "media")
        self.assertEqual(move, "retry")
        move, r = setup.next_move(r, "install")
        self.assertEqual(move, "stop")

    def test_failures_must_be_in_a_row(self):
        _, r = setup.next_move(None, "activate")
        # A different stage failing next starts its own count.
        move, r = setup.next_move(r, "tune")
        self.assertEqual(move, "retry")
        self.assertEqual(r, {"stage": "tune", "fails": 1})

    def test_first_stage_goes_back_to_itself(self):
        _, r = setup.next_move(None, "media")
        move, r = setup.next_move(r, "media")
        self.assertEqual((move, r["back"]), ("back", "media"))

    def test_success_ends_recovery(self):
        _, r = setup.next_move(None, "tune")
        self.assertIsNone(setup.recovered(r, "tune"))
        _, r = setup.next_move(r, "tune")
        # Going back to activate: activate finishing is not the end of it,
        # tune finishing is.
        self.assertEqual(setup.recovered(r, "activate"), r)
        self.assertIsNone(setup.recovered(r, "tune"))


class Flow(unittest.TestCase):
    """work() with the stages replaced by scripted ones."""

    def setUp(self):
        self.saved_wait = setup.RETRY_WAIT
        setup.RETRY_WAIT = 0
        self.s = setup.Setup(Svc())
        self.ran, self.purged = [], []
        self.fail = {}
        self.s.purge = lambda stage: self.purged.append(stage)
        for stage in setup.STAGES:
            setattr(self.s, "step_" + stage, self.stage(stage))
        self.s.finish = lambda: self.s.save(running=False, stage="done")

    def tearDown(self):
        setup.RETRY_WAIT = self.saved_wait

    def stage(self, name):
        def run():
            flags = setup.Setup.STAGE_FLAGS[name]
            if all(self.s.done(f) for f in flags):
                return
            self.s.set_stage(name, "active")
            self.ran.append(name)
            if self.fail.get(name):
                self.fail[name] -= 1
                raise RuntimeError(f"{name} broke")
            for f in flags:
                self.s.mark(f)
            self.s.stage_done(name)
        return run

    def test_one_failure_is_tried_again(self):
        self.fail = {"activate": 1}
        self.s.work()
        self.assertEqual(self.ran, ["media", "install", "activate", "activate", "tune"])
        self.assertEqual(self.purged, [])
        rec = self.s.rec
        self.assertEqual(rec["stage"], "done")
        self.assertIsNone(rec.get("failed"))
        self.assertIsNone(rec.get("recovery"))
        self.assertIsNone(rec.get("notice"))

    def test_two_failures_purge_and_go_back(self):
        self.fail = {"install": 2}
        notices = []
        save = self.s.save

        def watch(**changes):
            save(**changes)
            if changes.get("notice"):
                notices.append(changes["notice"]["text"])
        self.s.save = watch
        self.s.work()
        self.assertEqual(self.ran, ["media", "install", "install", "media", "install", "activate", "tune"])
        # The retry starts the install from the installer (nothing copied
        # yet); going back clears it again.
        self.assertEqual(self.purged, ["install", "install"])
        self.assertEqual(notices, [setup.RETRY_NOTICE, setup.BACK_NOTICE])
        self.assertEqual(self.s.rec["stage"], "done")
        self.assertIsNone(self.s.rec.get("recovery"))

    def test_install_retry_keeps_a_copied_windows(self):
        self.s.save(copied_at=1)
        self.fail = {"install": 1}
        self.s.work()
        self.assertEqual(self.purged, [])

    def test_going_back_failing_twice_shows_the_problem(self):
        self.fail = {"tune": 4}
        self.s.work()
        # tune, tune again, back to activate and tune, tune once more: stop.
        self.assertEqual(self.ran, ["media", "install", "activate", "tune", "tune", "activate", "tune", "tune"])
        self.assertEqual(self.purged, ["tune"])
        rec = self.s.rec
        self.assertTrue(rec["running"])
        self.assertEqual(rec["problem"]["kind"], "failed")
        self.assertIn("tune broke", rec["problem"]["detail"])
        self.assertTrue(rec["failed"])
        self.assertEqual(rec["stages"]["tune"]["state"], "failed")
        self.assertIsNone(rec.get("notice"))

    def test_try_again_starts_the_tries_afresh(self):
        self.fail = {"tune": 4}
        self.s.work()
        self.s.launch = lambda: None
        self.assertEqual(self.s.start({}, 1000), "")
        self.assertIsNone(self.s.rec.get("recovery"))
        self.assertIsNone(self.s.rec.get("failed"))

    def test_problem_only_the_person_can_fix_stops_at_once(self):
        def media():
            self.ran.append("media")
            raise setup.Problem("failed", "This PC's licence couldn't be read.", retry=False)
        self.s.step_media = media
        self.s.work()
        self.assertEqual(self.ran, ["media"])
        self.assertEqual(self.s.rec["failed"], "This PC's licence couldn't be read.")

    def test_downloads_still_pause(self):
        def media():
            raise setup.Problem("download", "Microsoft didn't allow the download from here.")
        self.s.step_media = media
        with online_as([True]):
            self.s.work()
        self.assertTrue(self.s.rec["paused"])
        self.assertEqual(self.s.rec["problem"], {"kind": "download", "text": "Microsoft didn't allow the download from here."})
        self.assertIsNone(self.s.rec.get("recovery"))

    def test_offline_waits_and_carries_on_by_itself(self):
        tries = {"media": 1}
        problems = []
        save = self.s.save

        def watch(**changes):
            save(**changes)
            if "problem" in changes:
                problems.append(changes["problem"])
        self.s.save = watch

        def media():
            self.ran.append("media")
            if tries["media"]:
                tries["media"] -= 1
                raise setup.Problem("download", "Windows mode couldn't download the parts it runs on.")
            self.s.stage_done("media")
        self.s.step_media = media
        # Offline when the step fails and for two looks after, then back.
        with online_as([False, False, False, True]):
            self.s.work()
        self.assertEqual(self.ran[:2], ["media", "media"])
        self.assertEqual(self.s.rec["stage"], "done")
        self.assertFalse(self.s.rec.get("paused"))
        self.assertIsNone(self.s.rec.get("problem"))
        offline = [p for p in problems if p and p.get("offline")]
        self.assertEqual(len(offline), 1)
        self.assertEqual(offline[0]["text"], setup.OFFLINE_TEXT)

    def test_start_over_while_offline_stops_the_wait(self):
        def media():
            raise setup.Problem("download", "The download stopped.")
        self.s.step_media = media
        self.s.svc.refresh = lambda: None
        with online_as([False] * 1000):
            worker = threading.Thread(target=self.s.work)
            self.s.thread = worker
            worker.start()
            deadline = time.monotonic() + 5
            while not (self.s.rec.get("problem") or {}).get("offline") and time.monotonic() < deadline:
                time.sleep(0.01)
            self.assertTrue(self.s.rec["problem"]["offline"])
            self.s.stop.set()
            self.s.resume_event.set()
            worker.join(5)
        self.assertFalse(worker.is_alive())

    def test_nothing_is_written_once_start_over_cleared_the_record(self):
        self.s.stop.set()
        self.s.svc.state.pop("setup")
        self.s.save(download={"received": 1})
        self.s.set_stage("media", "active", 50)
        self.assertNotIn("setup", self.s.svc.state)

    def test_missing_result_of_an_earlier_stage_is_redone(self):
        gone = {"once": True}
        tune = self.s.step_tune

        def step_tune():
            if gone["once"] and self.s.done("install"):
                gone["once"] = False
                raise setup.Redo("install", "the virtual PC's disk is missing")
            tune()
        self.s.step_tune = step_tune
        self.s.work()
        self.assertEqual(self.ran, ["media", "install", "activate", "install", "activate", "tune"])
        self.assertEqual(self.purged, ["install"])
        # Not a failure: no tries used.
        self.assertIsNone(self.s.rec.get("recovery"))

    def test_stop_ends_the_worker(self):
        self.s.stop.set()
        self.fail = {"install": 1}
        self.s.work()
        self.assertEqual(self.ran, ["media", "install"])


class StateFolder(unittest.TestCase):
    """Setup on a temporary state folder, with virsh answered here."""

    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.saved = {k: getattr(setup, k) for k in ("CACHE", "SECRETS", "DISK", "WINDOWS_ISO", "VIRTIO", "PAYLOAD",
                                                     "TEMPLATES", "_remove")}
        self.saved_virsh = (setup.virsh.state, setup.virsh.run, setup.virsh.defined_memory)
        self.saved_state_dir = setup.config.STATE_DIR
        cache = os.path.join(self.tmp, "cache")
        os.makedirs(cache)
        setup.config.STATE_DIR = self.tmp
        setup.CACHE, setup.SECRETS = cache, os.path.join(self.tmp, "secrets")
        setup.DISK = os.path.join(self.tmp, "windows.qcow2")
        setup.WINDOWS_ISO = os.path.join(cache, "windows.iso")
        setup.VIRTIO = os.path.join(cache, "virtio-win.iso")
        setup.PAYLOAD = os.path.join(cache, "payload.iso")
        setup.TEMPLATES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "templates")
        self.domain = {"state": "shut off"}
        self.calls = []
        setup.virsh.state = lambda d: self.domain["state"]
        setup.virsh.defined_memory = lambda d: 4096

        def run(*args, **kw):
            self.calls.append(args)
            if args[0] == "define":
                with open(args[1]) as f:
                    self.defined = f.read()
            if args[0] == "undefine":
                self.domain["state"] = ""
            return "00000000-0000-0000-0000-000000000000" if args[0] == "domuuid" else ""
        setup.virsh.run = run
        self.s = setup.Setup(Svc())
        self.made = []
        self.s.network = lambda: self.made.append("network")
        self.s.step_media = lambda: self.made.append("media")
        self.s.prepare_licence = lambda: self.made.append("licence")

        def payload():
            self.made.append("payload")
            self.touch(setup.PAYLOAD)
        self.s.payload = payload

    def tearDown(self):
        for k, v in self.saved.items():
            setattr(setup, k, v)
        setup.virsh.state, setup.virsh.run, setup.virsh.defined_memory = self.saved_virsh
        setup.config.STATE_DIR = self.saved_state_dir
        shutil.rmtree(self.tmp, ignore_errors=True)

    @staticmethod
    def touch(path, iso=False):
        with open(path, "wb") as f:
            if iso:
                f.truncate(60 * 1000 ** 2)
                f.seek(0x8001)
                f.write(b"CD001")

    def downloads(self):
        self.touch(setup.WINDOWS_ISO, iso=True)
        self.touch(setup.VIRTIO, iso=True)


class Files(StateFolder):
    """prepare_start, define and purge on a temporary state folder."""

    def test_missing_payload_is_made_again_before_starting(self):
        # Alex's case: the virtual PC was defined, its payload had gone, and
        # every try failed at once in virsh start.
        self.downloads()
        self.touch(setup.DISK)
        self.s.save(install_started=1)
        self.s.define = lambda: self.made.append("define")
        st = self.s.prepare_start("prismos-windows")
        self.assertEqual(st, "shut off")
        self.assertEqual(self.made, ["licence", "payload", "network", "define"])
        self.assertTrue(os.path.exists(setup.PAYLOAD))

    def test_missing_download_goes_back_to_media(self):
        self.touch(setup.VIRTIO, iso=True)
        self.touch(setup.PAYLOAD)
        self.s.define = lambda: self.made.append("define")
        self.s.prepare_start("prismos-windows")
        self.assertEqual(self.made[0], "media")

    def test_running_virtual_pc_is_left_alone(self):
        self.domain["state"] = "running"
        self.assertEqual(self.s.prepare_start("prismos-windows"), "running")
        self.assertEqual(self.made, [])

    def test_missing_disk_after_install_redoes_install(self):
        self.s.mark("install")
        with self.assertRaises(setup.Redo) as caught:
            self.s.prepare_start("prismos-windows")
        self.assertEqual(caught.exception.stage, "install")

    @unittest.skipUnless(os.path.exists("/proc/cpuinfo"), "Linux only")
    def test_disc_no_longer_needed_is_left_out(self):
        # Windows has copied itself to the disk and its installer has gone:
        # the drive is defined empty instead of fetching 6 GB again.
        self.touch(setup.VIRTIO, iso=True)
        self.touch(setup.PAYLOAD)
        self.touch(setup.DISK)
        self.s.save(install_started=1, copied_at=2)
        self.s.cfg.update(network="prismos-win", share_root=os.path.join(self.tmp, "share"))
        self.s.prepare_start("prismos-windows")
        self.assertNotIn("media", self.made)
        self.assertNotIn(setup.WINDOWS_ISO, self.defined)
        self.assertIn(setup.VIRTIO, self.defined)
        self.assertIn(setup.PAYLOAD, self.defined)
        self.assertIn("<target dev='sda' bus='sata'/>", self.defined)

    def test_purge_install_only_touches_its_own_files(self):
        share = os.path.join(self.tmp, "share", "Documents")
        os.makedirs(share)
        self.touch(os.path.join(share, "letter.docx"))
        self.downloads()
        for path in (setup.DISK, setup.PAYLOAD, os.path.join(self.tmp, "domain.xml"), os.path.join(self.tmp, "network.xml")):
            self.touch(path)
        self.s.save(install_started=5, booted_at=5, boot_tries=2, copied_at=9)
        self.s.purge("install")
        for gone in (setup.DISK, setup.PAYLOAD, os.path.join(self.tmp, "domain.xml")):
            self.assertFalse(os.path.exists(gone), gone)
        for kept in (setup.WINDOWS_ISO, setup.VIRTIO, os.path.join(self.tmp, "network.xml"),
                     os.path.join(share, "letter.docx")):
            self.assertTrue(os.path.exists(kept), kept)
        self.assertIn(("undefine", "prismos-windows", "--nvram", "--managed-save"), self.calls)
        self.assertFalse(self.s.rec.get("install_started"))
        self.assertFalse(self.s.rec.get("copied_at"))

    def test_purge_media_keeps_a_finished_download_and_the_typed_key(self):
        self.downloads()
        os.makedirs(setup.SECRETS)
        for name in ("key", "msdm.bin", setup.ACTIVATION_KEY):
            self.touch(os.path.join(setup.SECRETS, name))
        self.touch(setup.WINDOWS_ISO + ".part")
        self.s.purge("media")
        self.assertTrue(os.path.exists(setup.WINDOWS_ISO))
        self.assertTrue(os.path.exists(setup.VIRTIO))
        self.assertFalse(os.path.exists(setup.WINDOWS_ISO + ".part"))
        self.assertFalse(os.path.exists(os.path.join(setup.SECRETS, "key")))
        self.assertTrue(os.path.exists(os.path.join(setup.SECRETS, setup.ACTIVATION_KEY)))

    def test_install_cut_short_starts_again_from_the_installer(self):
        class Started(Exception):
            pass
        purged = []
        self.s.purge = lambda stage: (purged.append(stage), self.s.save(install_started=None))

        def prepare(domain):
            raise Started()
        self.s.prepare_start = prepare
        self.touch(setup.DISK)
        self.s.save(install_started=1, booted_at=1)
        with self.assertRaises(Started):
            self.s.step_install()
        self.assertEqual(purged, ["install"])
        # Once Windows has copied itself, a restart carries on from the disk.
        purged.clear()
        self.s.save(install_started=1, copied_at=2)
        with self.assertRaises(Started):
            self.s.step_install()
        self.assertEqual(purged, [])

    def test_needs(self):
        self.assertEqual(self.s.needs(), {setup.WINDOWS_ISO: True, setup.VIRTIO: True, setup.PAYLOAD: True})
        self.s.save(copied_at=1)
        self.assertFalse(self.s.needs()[setup.WINDOWS_ISO])
        self.s.mark("tune")
        self.assertFalse(self.s.needs()[setup.VIRTIO])


class ShutdownDuringSetup(StateFolder):
    """The PC restarting part way through setup (issue 297): Windows is
    saved with its writes flushed, or switched off, within the PC's
    shutdown budget, and setup carries on from there afterwards."""

    def setUp(self):
        super().setUp()
        self.domain["state"] = "running"
        self.svc_calls = []
        self.save_fails = False
        svc = self.s.svc

        def do_save(timeout=300):
            self.svc_calls.append(("save", timeout))
            if self.save_fails:
                raise setup.virsh.VirshError("virsh managedsave took longer than 10 s")
            self.domain["state"] = "saved"
        svc.do_save = do_save
        svc.save_ok = lambda: True
        svc.stop_windows = lambda wait: self.svc_calls.append(("shutdown", wait))
        self.saved_sync, self.saved_boot = setup.os.sync, setup.boot_id
        setup.os.sync = lambda: self.svc_calls.append(("sync",))
        self.boot = "boot-a"
        setup.boot_id = lambda: self.boot
        self.s.save(install_started=1, booted_at=1, fast_disk="boot-a")

    def tearDown(self):
        setup.os.sync, setup.boot_id = self.saved_sync, self.saved_boot
        super().tearDown()

    def test_installing_windows_is_saved_and_flushed(self):
        self.s.pc_shutting_down(50)
        self.assertTrue(self.s.stop.is_set())
        self.assertEqual([c[0] for c in self.svc_calls], ["save", "sync"])
        self.assertLessEqual(self.svc_calls[0][1], 50)
        self.assertEqual(self.s.rec["fast_disk_kept"], "boot-a")
        self.assertTrue(self.s.rec["running"])

    def test_after_the_restart_the_install_carries_on(self):
        self.downloads()
        self.touch(setup.DISK)
        self.touch(setup.PAYLOAD)
        self.s.pc_shutting_down(50)
        self.boot = "boot-b"
        self.assertEqual(self.s.prepare_start("prismos-windows"), "saved")
        self.assertEqual(self.s.rec["fast_disk"], "boot-b")
        self.assertIsNone(self.s.rec.get("fast_disk_kept"))
        self.assertNotIn(("managedsave-remove", "prismos-windows"), self.calls)

    def test_kept_before_copying_finished_is_not_started_again(self):
        class Started(Exception):
            pass
        purged = []
        self.s.purge = purged.append

        def prepare(domain):
            raise Started()
        self.s.prepare_start = prepare
        self.s.pc_shutting_down(50)
        with self.assertRaises(Started):
            self.s.step_install()
        self.assertEqual(purged, [])

    def test_a_save_that_fails_switches_windows_off_and_installs_again(self):
        self.save_fails = True
        self.s.pc_shutting_down(50)
        self.assertIn(("destroy", "prismos-windows"), self.calls)
        self.assertEqual(self.s.rec["fast_disk"], setup.SWITCHED_OFF)
        self.domain["state"] = "shut off"
        self.boot = "boot-b"
        with self.assertRaises(setup.Redo):
            self.s.prepare_start("prismos-windows")
        # Called off before the restart: the switched off install is redone
        # too, never started from a disk cut off part way.
        self.s.save(fast_disk=setup.SWITCHED_OFF)
        self.boot = "boot-a"
        with self.assertRaises(setup.Redo):
            self.s.prepare_start("prismos-windows")

    def test_saved_by_something_else_still_installs_again(self):
        self.domain["state"] = "saved"
        self.boot = "boot-b"
        with self.assertRaises(setup.Redo):
            self.s.prepare_start("prismos-windows")

    def test_past_the_fast_disk_windows_shuts_down_cleanly(self):
        self.s.save(fast_disk=None)
        self.s.pc_shutting_down(50)
        self.assertEqual(self.svc_calls[0][0], "shutdown")
        self.assertLessEqual(self.svc_calls[0][1], 50)

    def test_nothing_running_only_stops_the_worker(self):
        self.domain["state"] = "shut off"
        self.s.pc_shutting_down(50)
        self.assertTrue(self.s.stop.is_set())
        self.assertEqual(self.svc_calls, [])

    def test_the_worker_is_stopped_first(self):
        release = threading.Event()
        order = []

        def worker():
            release.wait(5)
            order.append("worker")
        self.s.thread = threading.Thread(target=worker, daemon=True)
        self.s.thread.start()
        self.s.resume_event = type("E", (), {"set": lambda _: release.set(), "wait": lambda _, t: None,
                                             "clear": lambda _: None})()
        self.s.pc_shutting_down(50)
        order.append("saved")
        self.assertEqual(order, ["worker", "saved"])

    def test_a_step_cut_short_by_the_shutdown_is_no_failure(self):
        self.s.stop.set()

        def install():
            raise setup.Problem("failed", "Windows switched itself off while installing. Try again.")
        self.s.stages = install
        self.s.work()
        self.assertIsNone(self.s.rec.get("failed"))
        self.assertIsNone(self.s.rec.get("recovery"))
        self.assertTrue(self.s.rec["running"])

    def test_called_off_carries_on(self):
        launched = []
        self.s.launch = lambda: launched.append(True)
        self.s.pc_shutting_down(50)
        self.s.shutdown_called_off()
        self.assertIsNone(self.s.rec.get("fast_disk_kept"))
        self.assertEqual(launched, [True])


class StalledStep(unittest.TestCase):
    """setup.ps1 sitting on one step inside Windows (issue 293, 96%): an
    optional step is skipped and setup.ps1 runs on from the next, any other
    stops with the problem rather than waiting out TUNE_LIMIT."""

    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.saved = (setup.LOG, setup.qga.powershell, setup.qga.read_file, setup.virsh.state, setup.time.sleep,
                      setup.time.monotonic)
        setup.LOG = os.path.join(self.tmp, "setup.log")
        self.clock = [1000.0]
        setup.time.sleep = lambda n: self.clock.__setitem__(0, self.clock[0] + n)
        setup.time.monotonic = lambda: self.clock[0]
        setup.virsh.state = lambda d: "running"
        self.scripts = []
        self.guest = {"stage": {"name": "startup-trim", "state": "running"}, "ready": None}
        setup.qga.powershell = self.powershell
        setup.qga.read_file = self.read_file
        self.reads = 0
        self.s = setup.Setup(Svc())
        self.s.ensure_running = lambda domain: None

    def tearDown(self):
        (setup.LOG, setup.qga.powershell, setup.qga.read_file, setup.virsh.state, setup.time.sleep,
         setup.time.monotonic) = self.saved
        shutil.rmtree(self.tmp, ignore_errors=True)

    def read_file(self, domain, path, most=64 * 1024):
        import json
        self.reads += 1
        value = self.guest["ready"] if path.endswith("ready.json") else self.guest["stage"]
        # As PowerShell 5's Set-Content -Encoding UTF8 writes it.
        return b"\xef\xbb\xbf" + json.dumps(value).encode() + b"\r\n" if value else None

    def powershell(self, domain, script, timeout=60):
        self.scripts.append(script)
        if "done-startup-trim" in script:
            return 0, "skipped", ""
        if "Register-ScheduledTask" in script:
            self.guest["stage"] = {"name": "opengl", "state": "running"}
            self.guest["ready"] = {"edition": "Professional"}
            return 0, "started", ""
        return 0, "", ""

    def test_an_optional_step_is_skipped_and_setup_carries_on(self):
        self.s.step_tune()
        self.assertTrue(self.s.done("tune"))
        self.assertEqual(self.s.rec["skipped_steps"], ["startup-trim"])
        self.assertEqual(self.s.rec["notice"], None)
        skip = next(sc for sc in self.scripts if "done-startup-trim" in sc)
        self.assertIn("Stop-Tree", skip)
        rerun = next(sc for sc in self.scripts if "Register-ScheduledTask" in sc)
        # The stalled copy is ended before another starts.
        self.assertLess(rerun.index("Stop-Tree"), rerun.index("Register-ScheduledTask"))
        with open(setup.LOG) as f:
            log = f.read()
        self.assertIn("inside Windows: startup-trim running", log)
        self.assertIn("has been on startup-trim for over 30 minutes", log)

    def test_waits_while_the_step_is_still_within_its_time(self):
        real = self.read_file

        def read_file(domain, path, most=64 * 1024):
            if path.endswith("stage.json") and self.clock[0] > 1000 + setup.GUEST_STEP_LIMIT - 60:
                self.guest["ready"] = {"edition": "Professional"}
            return real(domain, path, most)
        setup.qga.read_file = read_file
        self.s.step_tune()
        self.assertNotIn("skipped_steps", self.s.rec)

    def test_progress_is_read_without_starting_powershell(self):
        # Issue 402: two PowerShells every ten seconds, each over a minute
        # to start in a nested virtual PC, piled up inside Windows.
        self.guest["stage"] = {"name": "opengl", "state": "running"}
        real = self.read_file

        def read_file(domain, path, most=64 * 1024):
            if self.reads > 20:
                self.guest["ready"] = {"edition": "Professional"}
            return real(domain, path, most)
        setup.qga.read_file = read_file
        started = self.clock[0]
        self.s.step_tune()
        self.assertTrue(self.s.done("tune"))
        self.assertGreater(self.reads, 20)
        # Only the check, now and then, that a missing ready.json really is.
        checks = [sc for sc in self.scripts if "Get-Content -Raw" in sc]
        self.assertTrue(all("ready.json" in sc for sc in checks))
        self.assertLessEqual(len(checks), (self.clock[0] - started) // setup.GUEST_READ_CHECK + 1)
        self.assertTrue(self.s.native_reads)

    def test_guest_json_takes_what_powershell_writes(self):
        for data, want in ((b"\xef\xbb\xbf{\"a\": 1}\r\n", {"a": 1}), ('{"a": 2}'.encode("utf-16"), {"a": 2}),
                           (b'{"a": ', None), (b"", None), (b'"text"', None)):
            setup.qga.read_file = lambda domain, path, most=0, data=data: data
            self.assertEqual(self.s._guest_json(r"C:\x.json"), want)


    def test_a_step_windows_mode_needs_stops_with_the_problem(self):
        self.guest["stage"] = {"name": "remote-desktop", "state": "running"}
        with self.assertRaises(setup.Problem) as e:
            self.s.step_tune()
        self.assertEqual(e.exception.text, setup.STEP_STALLED)
        self.assertIn("remote-desktop", e.exception.detail)
        self.assertFalse(any("Register-ScheduledTask" in sc for sc in self.scripts))

    def test_a_step_already_skipped_once_is_not_skipped_again(self):
        self.s.save(skipped_steps=["startup-trim"])
        with self.assertRaises(setup.Problem):
            self.s.step_tune()


class QuietInstall(unittest.TestCase):
    """Windows sitting on a screen during the install, its agent silent
    (issues 395 and 402): setup saves the screen and stops with the problem
    after INSTALL_QUIET rather than saying nothing until INSTALL_LIMIT."""

    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        names = ("LOG", "disk_used", "slow_disk")
        self.saved = ({k: getattr(setup, k) for k in names}, setup.config.STATE_DIR,
                      (setup.qga.ping, setup.virsh.state, setup.virsh.io_bytes, setup.virsh.screenshot,
                       setup.time.sleep, setup.time.monotonic, setup.time.time))
        setup.LOG = os.path.join(self.tmp, "setup.log")
        setup.config.STATE_DIR = self.tmp
        self.clock = [100000.0]

        def sleep(n):
            self.clock[0] += n
        setup.time.sleep = sleep
        setup.time.monotonic = lambda: self.clock[0]
        setup.time.time = lambda: self.clock[0]
        setup.slow_disk = lambda path: False
        setup.qga.ping = lambda domain, timeout=3: False
        setup.virsh.state = lambda domain: "running"
        self.used = 5 * 1000 ** 3
        setup.disk_used = lambda path: self.used
        # Busy for ten minutes, then a trickle.
        setup.virsh.io_bytes = lambda domain, dev: (
            int(min(self.clock[0] - 100000, 600) * 50 * 1000 ** 2 + (self.clock[0] - 100000) * 1000)
            if dev == "vda" else 0)
        self.shots = []

        def screenshot(domain, path):
            self.shots.append(path)
            with open(path, "wb") as f:
                f.write(b"P6 1 1 255 \0\0\0")
            return True
        setup.virsh.screenshot = screenshot
        self.s = setup.Setup(Svc())
        self.s.prepare_start = lambda domain: "running"
        self.s.weigh = lambda domain, spare: None
        self.s.save(install_started=int(self.clock[0]), booted_at=int(self.clock[0]), boot_tries=1)

    def tearDown(self):
        names, setup.config.STATE_DIR, fns = self.saved
        for k, v in names.items():
            setattr(setup, k, v)
        (setup.qga.ping, setup.virsh.state, setup.virsh.io_bytes, setup.virsh.screenshot,
         setup.time.sleep, setup.time.monotonic, setup.time.time) = fns
        shutil.rmtree(self.tmp, ignore_errors=True)

    def test_a_quiet_install_stops_with_the_screen_saved(self):
        with self.assertRaises(setup.Problem) as e:
            self.s.step_install()
        self.assertEqual(e.exception.text, setup.INSTALL_STALLED)
        waited = self.clock[0] - 100000
        self.assertGreater(waited, setup.INSTALL_QUIET)
        self.assertLess(waited, setup.INSTALL_QUIET + 900)
        self.assertTrue(os.path.exists(os.path.join(self.tmp, "windows-screen.png")))
        with open(setup.LOG) as f:
            log = f.read()
        self.assertIn("Windows Setup has started", log)
        self.assertIn("installing: 5.0 GB on Windows' disk", log)
        self.assertIn("agent not answering", log)

    def test_a_busy_install_carries_on_until_windows_answers(self):
        setup.virsh.io_bytes = lambda domain, dev: int((self.clock[0] - 100000) * 1000 ** 2)
        setup.qga.ping = lambda domain, timeout=3: self.clock[0] - 100000 > 3 * setup.INSTALL_QUIET
        self.s.step_install()
        self.assertTrue(self.s.done("install"))
        self.assertEqual(self.shots, [])

    def test_counts_it_cannot_read_never_look_quiet(self):
        setup.virsh.io_bytes = lambda domain, dev: None
        setup.qga.ping = lambda domain, timeout=3: self.clock[0] - 100000 > 3 * setup.INSTALL_QUIET
        self.s.step_install()
        self.assertTrue(self.s.done("install"))


class GuestReadFallback(unittest.TestCase):
    """_guest_json when the agent's own file reads misbehave: PowerShell
    takes over, one at a time, and one that hangs is ended."""

    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.saved = (setup.LOG, setup.qga.read_file, setup.qga.powershell, setup.qga.kill, setup.qga.running,
                      setup.time.monotonic)
        setup.LOG = os.path.join(self.tmp, "setup.log")
        self.clock = [1000.0]
        setup.time.monotonic = lambda: self.clock[0]
        self.native = []
        self.ps = []
        self.killed = []
        self.alive = set()
        self.file = '{"name": "theme", "state": "running"}'
        self.ps_answer = "file"

        def read_file(domain, path, most=0):
            self.native.append(path)
            raise setup.qga.ReadFailed("The command guest-file-open has been disabled for this instance")

        def powershell(domain, script, timeout=60):
            self.ps.append(script)
            if self.ps_answer == "hang":
                self.alive.add(len(self.ps))
                raise setup.qga.GuestTimeout("still running", len(self.ps))
            return 0, self.file, ""

        def kill(domain, pid):
            self.killed.append(pid)
            if self.ps_answer != "unkillable":
                self.alive.discard(pid)
            return pid not in self.alive
        setup.qga.read_file = read_file
        setup.qga.powershell = powershell
        setup.qga.kill = kill
        setup.qga.running = lambda domain, pid: pid in self.alive
        self.s = setup.Setup(Svc())

    def tearDown(self):
        (setup.LOG, setup.qga.read_file, setup.qga.powershell, setup.qga.kill, setup.qga.running,
         setup.time.monotonic) = self.saved
        shutil.rmtree(self.tmp, ignore_errors=True)

    def test_powershell_takes_over_when_file_reads_fail(self):
        for _ in range(3):
            self.assertEqual(self.s._guest_json(r"C:\ProgramData\PrismOS\stage.json")["name"], "theme")
        self.assertEqual(len(self.native), 1)
        self.assertEqual(len(self.ps), 3)
        with open(setup.LOG) as f:
            self.assertIn("reading them with PowerShell instead", f.read())

    def test_a_hung_powershell_is_ended(self):
        self.ps_answer = "hang"
        self.assertIsNone(self.s._guest_json(r"C:\x.json"))
        self.assertEqual(self.killed, [1])
        self.assertIsNone(self.s._guest_json(r"C:\x.json"))
        self.assertEqual(len(self.ps), 2)

    def test_no_second_powershell_while_one_cannot_be_ended(self):
        self.ps_answer = "unkillable"
        self.alive.add(1)
        self.s.ps_pid = 1
        for _ in range(5):
            self.assertIsNone(self.s._guest_json(r"C:\x.json"))
        self.assertEqual(self.ps, [])
        self.alive.clear()
        self.ps_answer = "file"
        self.assertEqual(self.s._guest_json(r"C:\x.json")["state"], "running")
        self.assertEqual(len(self.ps), 1)

    def test_a_file_the_agent_calls_missing_is_looked_for_with_powershell(self):
        setup.qga.read_file = lambda domain, path, most=0: (self.native.append(path), None)[1]
        self.assertEqual(self.s._guest_json(r"C:\x.json")["name"], "theme")
        self.assertFalse(self.s.native_reads)
        with open(setup.LOG) as f:
            self.assertIn("reading with PowerShell from now on", f.read())

    def test_a_missing_file_is_checked_with_powershell_only_now_and_then(self):
        setup.qga.read_file = lambda domain, path, most=0: (self.native.append(path), None)[1]
        self.file = ""
        for _ in range(30):
            self.assertIsNone(self.s._guest_json(r"C:\x.json"))
            self.clock[0] += 10
        self.assertEqual(len(self.native), 30)
        self.assertEqual(len(self.ps), 3)
        self.assertTrue(self.s.native_reads)


class AgentFileReads(unittest.TestCase):
    """qga.read_file and run on the agent's answers."""

    def setUp(self):
        self.saved = setup.virsh.agent_command, setup.qga.time.sleep, setup.qga.time.monotonic
        self.clock = [0.0]
        setup.qga.time.sleep = lambda n: self.clock.__setitem__(0, self.clock[0] + n)
        setup.qga.time.monotonic = lambda: self.clock[0]

    def tearDown(self):
        setup.virsh.agent_command, setup.qga.time.sleep, setup.qga.time.monotonic = self.saved

    def answer(self, fn):
        setup.virsh.agent_command = lambda domain, command, timeout=10: fn(command)

    def test_missing_file_is_none_and_a_broken_agent_is_an_error(self):
        def missing(c):
            raise setup.virsh.VirshError("unable to execute QEMU agent command 'guest-file-open': failed to open file "
                                         "'C:\\x': Das System kann die angegebene Datei nicht finden.")
        self.answer(missing)
        self.assertIsNone(setup.qga.read_file("d", r"C:\x"))

        def disabled(c):
            raise setup.virsh.VirshError("The command guest-file-open has been disabled for this instance")
        self.answer(disabled)
        with self.assertRaises(setup.qga.ReadFailed):
            setup.qga.read_file("d", r"C:\x")

    def test_read_closes_its_handle(self):
        import base64
        calls = []

        def agent(c):
            calls.append(c["execute"])
            return {"return": 7 if c["execute"] == "guest-file-open" else
                    {"buf-b64": base64.b64encode(b"hi").decode()} if c["execute"] == "guest-file-read" else {}}
        self.answer(agent)
        self.assertEqual(setup.qga.read_file("d", r"C:\x"), b"hi")
        self.assertEqual(calls, ["guest-file-open", "guest-file-read", "guest-file-close"])

    def test_a_timed_out_program_names_its_pid(self):
        self.answer(lambda c: {"return": {"pid": 42} if c["execute"] == "guest-exec" else {"exited": False}})
        with self.assertRaises(setup.qga.GuestTimeout) as e:
            setup.qga.run("d", "x.exe", [], 5)
        self.assertEqual(e.exception.pid, 42)


if __name__ == "__main__":
    unittest.main()
