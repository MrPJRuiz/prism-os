"""Host-safe unit tests. No real firmware variables or hardware are accessed."""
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

    def test_gpu_selection(self):
        def gpu(name, vendor, device, kind='030000'):
            d = self.root / name
            d.mkdir()
            for field, value in zip(('vendor', 'device', 'class'), (vendor, device, kind)):
                (d / field).write_text('0x' + value + '\n')
            return d
        amd = gpu('a', '1002', '2204')
        audio = gpu('b', '10de', '2204', '040300')
        rtx = gpu('c', '10de', '2204')
        old = gpu('d', '10de', '1340')
        detect = graphics['detect']
        table = '2204 620 615\n1340 580'
        self.assertEqual(detect([amd, audio], table), ([], False))
        self.assertEqual(detect([amd, rtx], table), (['2204'], True))
        self.assertFalse(detect([old, rtx], table)[1])
        self.assertFalse(detect([rtx], '')[1])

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

    def test_stable_untouched(self):
        suite = self.root / 'sources'
        suite.write_text('Suites: stable\n')
        (self.root / 'linux.deb').touch()
        probe = graphics['probe']
        with patch.dict(probe.__globals__, SUITE=suite, PAYLOAD=self.root):
            self.assertEqual(probe(), {'beta': False})


if __name__ == '__main__':
    unittest.main()
