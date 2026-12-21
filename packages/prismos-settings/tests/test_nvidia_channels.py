"""Exercise release selection without a GPU, root privileges or any installations."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest


DATA = Path(__file__).resolve().parents[1] / 'data'


class DriverChannels(unittest.TestCase):
    def channels(self, device, repository=''):
        with tempfile.TemporaryDirectory() as workspace:
            root = Path(workspace)
            card = root / 'pci' / 'card'
            card.mkdir(parents=True)
            for key, value in [('class', '0x030000'), ('vendor', '0x10de'), ('device', device)]:
                (card / key).write_text(value)
            apt = root / 'apt-cache'
            apt.write_text('#!/bin/sh\nprintf "%s\\n" "$MOCK_DRIVERS"\n')
            apt.chmod(0o755)
            script = (DATA / 'settings-graphics-driver').read_text()
            script = script.replace('/sys/bus/pci/devices', str(root / 'pci'))
            script = script.replace('/usr/share/prismos/nvidia-branches.tsv', str(DATA / 'nvidia-branches.tsv'))
            script = script.replace('/usr/libexec/prismos/nvidia_channel.py', str(DATA / 'nvidia_channel.py'))
            env = dict(os.environ, PATH=str(root) + ':' + os.environ['PATH'], MOCK_DRIVERS=repository)
            result = subprocess.run(['sh', '-s', '--', 'channels'], input=script, text=True,
                                    capture_output=True, env=env, check=True)
            return result.stdout.splitlines()

    def test_rtx3090(self):
        self.assertEqual(self.channels('0x2204'), ['latest 620.85.02', 'beta 621.73.07'])

    def test_only_newer_stable_from_nvidia_wins(self):
        repo = 'https://developer.download.nvidia.com/compute/cuda/repos/debian13/x86_64'
        releases = '\n'.join(['nvidia-driver | 620.98.00-1 | https://example.org',
                              f'nvidia-driver | 621.73.07-1 | {repo}',
                              f'nvidia-driver | 620.90.00-1 | {repo}'])
        self.assertEqual(self.channels('0x2204', releases), ['latest 620.90.00', 'beta 621.73.07'])

    def test_legacy_and_unknown(self):
        self.assertEqual(self.channels('0x1340'), [])
        self.assertEqual(self.channels('0xffff'), [])

    def test_newest_compatible_patch_from_unsorted_cache(self):
        repo = 'https://developer.download.nvidia.com/compute/cuda/repos/debian13/x86_64'
        releases = '\n'.join(f'nvidia-driver | {v}-1 | {repo}' for v in
                             ('620.92.10', '620.100.01', '620.99.02', '620.101.beta', '621.80.01'))
        self.assertEqual(self.channels('0x2204', releases), ['latest 620.100.01', 'beta 621.73.07'])

    def test_legacy_patch(self):
        feed = 'nvidia-driver | 580.110.01-1 | https://updates.sysvoid.com/prism/nvidia nvidia-580/main amd64 Packages'
        self.assertEqual(self.channels('0x1340', feed), ['latest 580.110.01'])


if __name__ == '__main__':
    unittest.main()
