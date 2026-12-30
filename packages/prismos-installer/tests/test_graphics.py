"""Host-safe unit tests. No real firmware variables or hardware are accessed."""
import json
import os
import runpy
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

packages = Path(__file__).resolve().parents[2]
graphics = runpy.run_path(str(packages / 'prismos-installer/files/libexec/graphics'))
queue = runpy.run_path(str(packages / 'prismos-base/files/libexec/prism-enroll'))['queue']


class Graphics(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.pci = self.root / 'pci'
        self.drm = self.root / 'drm'
        self.pci.mkdir()
        self.drm.mkdir()
        (self.root / 'suite').write_text('Suites: beta\n')
        (self.root / 'linux.deb').touch()
        (self.root / 'table').write_text('# supported branches\n2204 620 615\n1340 580\n')
        (self.root / 'ids').write_text(
            '8086  Intel Corporation\n\t46a6  Alder Lake-P [Iris Xe Graphics]\n'
            '\t\t0001 0002  OEM subsystem\n\t56a0  DG2 [Arc A770]\n'
            '10de  NVIDIA Corporation\n\t2204  GA102 [GeForce RTX 3090]\n'
            '1002  AMD\n\t15bf  Phoenix1\n')
        (self.root / 'amd').write_text('# AMD\n1.0.0\n15BF,\tC1,\tAMD Radeon 780M Graphics\n')
        self.probe = graphics['probe']
        self.enterContext(patch.dict(self.probe.__globals__, PCI=self.pci, DRM=self.drm,
                          PCI_IDS=self.root / 'ids', AMD_IDS=self.root / 'amd',
                          SUITE=self.root / 'suite', TABLE=self.root / 'table',
                          PAYLOAD=self.root, STATE=self.root, secure_boot=lambda: 'on'))

    def gpu(self, slot, vendor, device, driver='', kind='030000'):
        d = self.pci / slot
        d.mkdir()
        for field, value in [('vendor', vendor), ('device', device), ('class', kind)]:
            (d / field).write_text('0x' + value + '\n')
        if driver:
            (d / 'driver').symlink_to('/drivers/' + driver)
        return d

    def node(self, name, device):
        node = self.drm / name
        node.mkdir()
        (node / 'device').symlink_to(device)

    def test_uncertain_boot_still_prepares_signed_install(self):
        self.gpu('01:00.0', '10de', '2204')
        for state in ('firmware-on', 'firmware-off', 'validation-disabled', 'unknown'):
            with self.subTest(state=state), patch.dict(self.probe.__globals__, secure_boot=lambda: state), patch('builtins.print'):
                graphics['prepare']()
                plan = json.loads((self.root / 'plan').read_text())
                self.assertTrue(plan['secure'] and plan['uncertain'] and plan['nvidia'])
                self.assertRegex(plan['code'], r'^[0-9]{8}$')

    def test_hybrid_laptop(self):
        self.gpu('01:00.0', '10de', '2204', 'nouveau', '030200')
        self.gpu('01:00.1', '10de', '1340', kind='040300')
        self.gpu('00:02.0', '8086', '46a6', 'i915')
        plan = self.probe()
        self.assertEqual(plan['cards'], ['2204'])
        self.assertTrue(plan['nvidia'])
        self.assertEqual([(g['name'], g['driver']) for g in plan['gpus']], [
            ('Intel Iris Xe Graphics', 'i915 · Mesa'),
            ('NVIDIA GeForce RTX 3090', 'NVIDIA 620')])

    def test_integrated_radeon_and_intel_discrete(self):
        d = self.gpu('a', '1002', '15bf', 'amdgpu')
        (d / 'revision').write_text('0xc1\n')
        self.gpu('b', '8086', '56a0', 'xe', '038000')
        self.assertEqual([(g['name'], g['driver']) for g in self.probe()['gpus']], [
            ('AMD Radeon 780M Graphics', 'AMDGPU · Mesa (RADV)'),
            ('Intel Arc A770', 'xe · Mesa')])
        (d / 'revision').write_text('0xff')
        self.assertEqual(self.probe()['gpus'][0]['name'], 'AMD Phoenix1')

    def test_duplicate_cards_mixed_branches_and_no_table_entries(self):
        for slot in ('a', 'b'):
            self.gpu(slot, '10de', '2204')
        self.assertEqual(self.probe()['cards'], ['2204', '2204'])
        self.assertEqual([g['slot'] for g in self.probe()['gpus']], ['a', 'b'])
        (self.root / 'table').write_text('')
        self.assertFalse(self.probe()['nvidia'])
        (self.root / 'table').write_text('2204 620\n1340 580\n')
        self.gpu('c', '10de', '1340')
        plan = self.probe()
        self.assertFalse(plan['nvidia'])
        self.assertEqual([g['driver'] for g in plan['gpus']], ['Nouveau · Mesa'] * 3)

    def test_drm_deduplication_and_usb(self):
        d = self.gpu('a', '1af4', '1050', 'virtio-pci')
        for name, module in [('virtio0', 'virtio_gpu'), ('usb', 'udl'), ('fb', 'simple-framebuffer')]:
            dev = (d if name == 'virtio0' else self.root) / name
            dev.mkdir()
            (dev / 'driver').symlink_to('/drivers/' + module)
            self.node('card' + str(len(list(self.drm.iterdir()))), dev)
        self.node('renderD128', d / 'virtio0')
        self.node('card0-HDMI-A-1', d)
        self.assertEqual([g['driver'] for g in self.probe()['gpus']], ['virtio_gpu', 'udl'])

    def test_drm_on_virtio_transport(self):
        pci = self.gpu('a', '1af4', '1050', 'virtio-pci')
        self.node('card0', pci)
        child = pci / 'virtio4'
        child.mkdir()
        (child / 'driver').symlink_to('/drivers/virtio_gpu')
        self.assertEqual([g['driver'] for g in self.probe()['gpus']], ['virtio_gpu'])

    def test_headless_and_unknown(self):
        self.assertEqual(self.probe()['gpus'], [])
        (self.root / 'ids').unlink()
        self.gpu('a', '1abc', '1234')
        g = self.probe()['gpus'][0]
        self.assertEqual((g['name'], g['driver']), ('PCI 1abc:1234', ''))

    def test_recheck_ignores_label_changes_but_detects_hotplug(self):
        inputs = graphics['installation_inputs']
        d = self.gpu('a', '8086', '46a6')
        original = inputs(self.probe())
        (d / 'driver').symlink_to('/drivers/i915')
        self.assertEqual(original, inputs(self.probe()))
        self.gpu('b', '1002', '15bf')
        self.assertNotEqual(original, inputs(self.probe()))

    def test_integrated_only_enrolls_just_kernel(self):
        self.gpu('a', '8086', '46a6', 'i915')
        plan = self.probe()
        self.assertTrue(plan['secure'])
        self.assertFalse(plan['nvidia'])
        with patch('builtins.print'):
            graphics['prepare']()
            with patch.object(subprocess, 'run', return_value=Mock(returncode=0)) as enroll:
                graphics['finish'](self.root)
                self.assertEqual([p.name for p in enroll.call_args.args[0][3:]], ['kernel.der'])
                self.assertRegex(enroll.call_args.kwargs['input'], r'^\d{8}\n$')

    def test_install_matches_displayed_plan(self):
        # Exercise the real install and finish branches against a fake root.
        # Only the external commands that would change disks or EFI are mocked.
        target = self.root / 'target'
        for folder in ('etc/dkms/framework.conf.d', 'boot', 'var/lib/dkms', 'usr/lib/prismos'):
            (target / folder).mkdir(parents=True)
        (target / 'etc/os-release').touch()
        for name in ('mok.key', 'mok.pub'):
            (target / 'var/lib/dkms' / name).touch()
        for prefix in ('vmlinuz-', 'initrd.img-'):
            (target / 'boot' / (prefix + os.uname().release)).touch()
        env = self.probe.__globals__
        suite = target / env['SUITE'].relative_to('/')
        suite.parent.mkdir(parents=True)
        suite.write_text('Suites: beta\n')
        image = target / env['PAYLOAD'].relative_to('/') / 'linux.deb'
        kernel = env['KERNEL']
        (target / 'usr/lib/prismos' / ('vmlinuz-' + kernel)).touch()

        def command(*args, **kwargs):
            if args[:2] == ('openssl', 'req'):
                args[args.index('-keyout') + 1].touch()
                args[args.index('-out') + 1].touch()
            if args[0] == 'sbsign':
                args[args.index('--output') + 1].touch()
            if 'modinfo' in args and 'vermagic' in args:
                return Mock(stdout=args[args.index('-k') + 1] + ' SMP')
            if 'cert' in args:
                return Mock(stdout='/var/lib/prismos/driver-signing/cert.der')
            return Mock(stdout='signed')

        self.gpu('a', '1002', '15bf', 'amdgpu')
        for extra, secure, expected in [(None, False, False), ('2204', True, True), ('1340', True, False)]:
            with self.subTest(extra=extra), patch.dict(env, secure_boot=lambda: 'on' if secure else 'off'), \
                    patch.dict(env, run=Mock(side_effect=command)), patch('builtins.print'):
                if extra:
                    self.gpu(extra, '10de', extra)
                image.touch()
                env['prepare']()
                plan = json.loads((self.root / 'plan').read_text())
                self.assertEqual(any(g['driver'] == 'NVIDIA 620' for g in plan['gpus']), expected)
                self.assertEqual('code' in plan, secure)
                env['install'](target)
                if expected:
                    key = target / 'var/lib/prismos/driver-signing/key.priv'
                    self.assertEqual(key.stat().st_mode & 0o777, 0o600)
                    conf = target / 'etc/dkms/framework.conf.d/50-prismos-driver-signing.conf'
                    self.assertIn('mok_signing_key=/var/lib/prismos/driver-signing/key.priv', conf.read_text())
                calls = [call.args for call in env['run'].call_args_list]
                self.assertEqual(sum(env['DRIVER'] in args for args in calls), int(expected))
                self.assertEqual(sum('dkms' in args for args in calls), int(expected))
                with patch.object(subprocess, 'run', return_value=Mock(returncode=0)) as enroll:
                    env['finish'](target)
                    if secure:
                        certs = [p.name for p in enroll.call_args.args[0][3:]]
                        self.assertEqual(certs, ['kernel.der', 'driver.der'] if expected else ['kernel.der'])
                    else:
                        enroll.assert_not_called()

    def test_one_request(self):
        certs = [self.root / n for n in ('kernel.der', 'driver.der')]
        for c in certs:
            c.touch()
        mok = Mock(side_effect=[Mock(stdout=s) for s in
                   ['not enrolled'] * 2 + ['', ''] + ['in the enrollment request'] * 2])
        with patch.dict(queue.__globals__, EFI=self.root, mok=mok), patch.object(subprocess, 'run') as boot:
            self.assertTrue(queue(certs, '01234567', '/boot/efi'))
            boot.assert_called_once_with(['/usr/libexec/prismos/prism-efi', '--enroll-next', '/boot/efi'], check=True)
            mok.assert_any_call('--timeout', '30', check=True)
            mok.assert_any_call('--import', *certs, input='01234567\n01234567\n', check=True)
            self.assertEqual(mok.call_count, 6)
            (self.root / 'MokNew-existing').touch()
            with self.assertRaises(RuntimeError):
                queue(certs, '01234567', '/boot/efi')
            self.assertEqual(mok.call_count, 6)

    def test_firmware_refusal(self):
        finish = graphics['finish']
        (self.root / 'plan').write_text('{"secure":true,"code":"01234567","nvidia":false}')
        with patch.dict(finish.__globals__, STATE=self.root), patch.object(
                subprocess, 'run', return_value=Mock(returncode=1)):
            finish(self.root)
        self.assertTrue((self.root / 'retry').is_file())
        self.assertFalse((self.root / 'plan').exists())

    def test_rc6_channels(self):
        suite = self.root / 'suite'
        (self.root / 'rc6').touch()
        for value in ('beta', 'stable', 'unknown'):
            suite.write_text('Suites: ' + value + '\n')
            self.assertEqual(self.probe()['beta'], value in ('beta', 'stable'))

    def test_stable_untouched(self):
        suite = self.root / 'sources'
        suite.write_text('Suites: stable\n')
        (self.root / 'linux.deb').touch()
        probe = graphics['probe']
        with patch.dict(probe.__globals__, SUITE=suite, PAYLOAD=self.root):
            self.assertEqual(probe(), {'beta': False})


if __name__ == '__main__':
    unittest.main()
