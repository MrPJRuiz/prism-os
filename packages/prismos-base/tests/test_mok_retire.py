import runpy
import struct
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

helper = runpy.run_path(str(Path(__file__).parents[1] / 'files/libexec/prism-mok-retire'))
prefix = 'Prism1-' + '1' * 20 + '-'
part, previous, other = (c * 32 for c in 'abc')


def subject(p, role='kernel', disk=prefix):
    return f'subject=OU={disk}{p},CN=Prism OS local {role}'


def esl(der):
    return struct.pack('<16sIII', helper['X509'].bytes_le, len(der)+44, 0, len(der)+16) + bytes(16) + der


class Retirement(unittest.TestCase):
    def test_both_kernel_trees_must_have_current_driver(self):
        check = helper['drivers_current']
        with TemporaryDirectory() as tmp, patch.dict(check.__globals__, KEYS=Path(tmp)):
            self.assertTrue(check([]))
            self.assertFalse(check(['fallback']))
            (Path(tmp)/'driver.der').touch()
            for other_key, expected in [('A1:BC', True), ('A1:BD', False), ('', False)]:
                with patch.dict(check.__globals__, output=lambda *args: {
                    '-serial': 'serial=00A1BC', 'main': '00:a1:bc', 'fallback': other_key
                }[args[-1]]):
                    self.assertEqual(check(['main', 'fallback']), expected)

    def test_only_replaced_partition(self):
        subjects = {1: subject(part), 2: subject(part, 'modules'),
                    3: subject(previous), 4: subject(previous, 'modules'),
                    5: subject(other), 6: subject(previous, disk='different-'),
                    7: 'subject=CN=Prism OS local kernel',
                    8: 'subject=CN=DKMS module signing key',
                    9: 'subject=CN=Debian Secure Boot CA', 10: subject(part)}
        select = helper['obsolete']
        self.assertEqual(select(subjects, {1, 2}, prefix, part, {part, other}), [3, 4])
        for active, mounted in [({1, 2, 11}, {part}), ({1, 2}, set()),
                                ({3}, {part}), (set(), {part}), ({1, 2}, {part, previous, other})]:
            self.assertEqual(select(subjects, active, prefix, part, mounted), [])

    def test_malformed_signature_lists(self):
        decode = helper['certificates']
        self.assertEqual(decode(esl(b'one') + esl(b'two')), [b'one', b'two'])
        for bad in (bytes(28), esl(b'a')[:-1], esl(b'ab') + bytes(4)):
            with self.assertRaises((ValueError, struct.error)):
                decode(bad)

    def test_unrelated_pending_request(self):
        with TemporaryDirectory() as tmp:
            path = Path(tmp)
            for f in ('retire-once', 'kernel.der', 'MokNew-example'):
                (path/f).touch()
            with patch.dict(helper['candidates'].__globals__, KEYS=path, EFI=path):
                self.assertEqual(helper['candidates'](), [])

    def test_only_exact_queued_keys_are_accepted(self):
        with TemporaryDirectory() as tmp:
            path = Path(tmp)
            old = [b'old', b'older']
            marker = path/'retire-once'
            marker.touch()
            pending = path/'MokDel-605dab50-e046-4300-abb6-3dd810dd8b23'
            with patch.dict(helper['request'].__globals__, KEYS=path, EFI=path, FLAG=path/'flag',
                            candidates=lambda: old, output=lambda *a, **k: 'already enrolled'), patch('builtins.print'):
                pending.write_bytes(bytes(4) + esl(b'other'))
                with self.assertRaises(ValueError):
                    helper['request'](old)
                self.assertTrue(marker.exists())
                pending.write_bytes(bytes(4) + esl(old[1]) + esl(old[0]))
                helper['request'](old)
                self.assertFalse(marker.exists())


if __name__ == '__main__':
    unittest.main()
