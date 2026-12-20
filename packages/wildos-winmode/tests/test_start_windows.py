"""Settings' Start Windows choice: started ahead of time after sign-in, or
only when a Windows app opens, whatever happens when no app is open, and
for the person's own Windows too."""

import unittest
from types import SimpleNamespace
from unittest import mock

from winmode import config, system

GB = 1024 ** 3


def service(**state):
    svc = system.Service.__new__(system.Service)
    svc.domain = "w"
    svc.memory = 4 * GB
    svc.busy_action = None
    svc.power = SimpleNamespace(on_battery=False)
    svc.state = dict({"when_idle": "automatic"}, **state)
    svc.saved, svc.told = 0, 0
    svc.save_state = lambda: setattr(svc, "saved", svc.saved + 1)
    svc.changed = lambda: setattr(svc, "told", svc.told + 1)
    svc.schedule_idle = lambda: None
    return svc


def blocker(svc):
    with mock.patch.object(system.virsh, "state", lambda d: "shut off"), \
            mock.patch.object(system.hostinfo, "under_pressure", lambda: False), \
            mock.patch.object(system.hostinfo, "meminfo", lambda: (24 * GB, 32 * GB)):
        return system.Service.prestart_blocker(svc)


class StartWindows(unittest.TestCase):
    def test_starts_with_the_pc_unless_chosen_otherwise(self):
        self.assertIsNone(blocker(service()))
        self.assertIsNone(blocker(service(start_windows="signin")))
        self.assertIn("Windows app", blocker(service(start_windows="app")))

    def test_the_choice_holds_whatever_happens_when_no_app_is_open(self):
        for policy in ("automatic", "keep", "save", "shutdown"):
            self.assertIn("Windows app", blocker(service(when_idle=policy, start_windows="app")))
            self.assertIsNone(blocker(service(when_idle=policy, start_windows="signin")))

    def test_save_to_disk_and_shut_down_still_wait_for_an_app_after_the_update(self):
        for policy, after in (("save", "app"), ("shutdown", "app"), ("automatic", None), ("keep", None)):
            state = {"when_idle": policy}
            system.keep_start_choice(state)
            self.assertEqual(state.get("start_windows"), after)
        chosen = {"when_idle": "save", "start_windows": "signin"}
        system.keep_start_choice(chosen)
        self.assertEqual(chosen["start_windows"], "signin")
        # Moved to Automatic later: still waits for an app.
        svc = service(**{"when_idle": "save", "start_windows": "app"})
        system.Service.m_set_option(svc, ":1.1", "whenIdle", "automatic")
        self.assertIn("Windows app", blocker(svc))

    def test_your_own_windows_waits_for_an_app_unless_chosen(self):
        own = {"account": "XPS"}
        self.assertIn("Windows app", blocker(service(existing=own)))
        self.assertIn("Windows app", blocker(service(existing=own, start_windows="app")))
        self.assertIsNone(blocker(service(existing=own, start_windows="signin")))
        self.assertEqual(system.Service.start_windows(service(existing=own)), "app")

    def test_settings_can_change_it(self):
        svc = service()
        self.assertEqual(system.Service.m_set_option(svc, ":1.1", "startWindows", "app"), "")
        self.assertEqual(svc.state["start_windows"], "app")
        self.assertEqual(svc.saved, 1)
        self.assertEqual(system.Service.m_set_option(svc, ":1.1", "start_windows", "signin"), "")
        self.assertEqual(svc.state["start_windows"], "signin")
        self.assertNotEqual(system.Service.m_set_option(svc, ":1.1", "startWindows", "never"), "")
        self.assertEqual(svc.state["when_idle"], "automatic")
        self.assertEqual(config.OPTION_KEYS["start_windows"], ("signin", "app"))


if __name__ == "__main__":
    unittest.main()
