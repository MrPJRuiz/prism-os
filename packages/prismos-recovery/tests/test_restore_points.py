"""Tests for the restore-points tool's pure helpers.

    python3 -I packages/prismos-recovery/tests/test_restore_points.py
"""

import importlib.machinery
import importlib.util
import os
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

HERE = os.path.dirname(os.path.abspath(__file__))
loader = importlib.machinery.SourceFileLoader("restore_points", os.path.join(HERE, "..", "files", "restore-points"))
spec = importlib.util.spec_from_loader("restore_points", loader)
rp = importlib.util.module_from_spec(spec)
loader.exec_module(rp)

FSTAB = """# /etc/fstab
UUID=1B34-06F8 /boot/efi vfat defaults,nofail 0 2
UUID=bf51522f-41e7-4724-9119-ce5ddc16442a /boot ext4 defaults,noatime 0 2
/dev/mapper/luks-x / btrfs subvol=/@ 0 0
"""

# What /proc/self/mounts shows while a restore point is being tried:
# grub-live's layer in memory over the read-only /boot partition.
PREVIEW_MOUNTS = """overlay / overlay rw,lowerdir=/run/prismos-snapshot/lower 0 0
/dev/vda2 /boot ext4 ro,noatime 0 0
/dev/vda1 /boot/efi vfat rw 0 0
overlay /boot overlay rw,lowerdir=/boot,upperdir=/run/grub-live/overlay_tmpfs_repo/1/upper 0 0
"""


class Tree:
    def __init__(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.path = self.tmp.name

    def write(self, rel, text):
        full = os.path.join(self.path, rel)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, "w") as f:
            f.write(text)
        return full


class PreviewBoot(unittest.TestCase):
    def setUp(self):
        self.top = Tree()
        self.running = Tree()
        self.mounts = self.running.write("mounts", PREVIEW_MOUNTS)

    def test_keeping_a_point_writes_the_boot_partition_not_the_layer(self):
        self.top.write("@/etc/fstab", FSTAB)
        folder, device = rp.preview_boot(self.top.path, self.mounts, self.running.path)
        self.assertIsNone(folder)
        self.assertEqual(device, "/dev/disk/by-uuid/bf51522f-41e7-4724-9119-ce5ddc16442a")

    def test_falls_back_to_the_running_systems_fstab(self):
        self.running.write("etc/fstab", FSTAB)
        folder, device = rp.preview_boot(self.top.path, self.mounts, self.running.path)
        self.assertEqual(device, "/dev/disk/by-uuid/bf51522f-41e7-4724-9119-ce5ddc16442a")

    def test_no_boot_partition_uses_the_systems_own_folder(self):
        self.top.write("@/etc/fstab", "/dev/mapper/luks-x / btrfs subvol=/@ 0 0\n")
        folder, device = rp.preview_boot(self.top.path, self.mounts, self.running.path)
        self.assertIsNone(device)
        self.assertEqual(folder, os.path.join(self.top.path, "@", "boot"))


class Fstab(unittest.TestCase):
    def test_devices(self):
        t = Tree()
        t.write("etc/fstab", FSTAB + "PARTUUID=abc /data ext4 defaults 0 2\nLABEL=x /x ext4 defaults 0 2\n/dev/sdb1 /y ext4 defaults 0 2\n")
        self.assertEqual(rp.fstab_device(t.path, "/boot/efi"), "/dev/disk/by-uuid/1B34-06F8")
        self.assertEqual(rp.fstab_device(t.path, "/data"), "/dev/disk/by-partuuid/abc")
        self.assertEqual(rp.fstab_device(t.path, "/x"), "/dev/disk/by-label/x")
        self.assertEqual(rp.fstab_device(t.path, "/y"), "/dev/sdb1")
        self.assertIsNone(rp.fstab_device(t.path, "/nothing"))
        self.assertTrue(rp.fstab_has(t.path, "/boot"))
        self.assertFalse(rp.fstab_has(t.path, "/home"))

    def test_commented_lines_are_skipped(self):
        t = Tree()
        t.write("etc/fstab", "#UUID=old /boot ext4 defaults 0 2\n")
        self.assertIsNone(rp.fstab_device(t.path, "/boot"))


class Retention(unittest.TestCase):
    def test_default_keeps_two_newest_points(self):
        store = Mock()
        store.config.return_value = rp.DEFAULTS.copy()
        points = [{"id": n, "kind": "update"} for n in range(1, 6)]
        store.points.side_effect = lambda: points.copy()

        def delete(_, pid):
            points.remove(next(p for p in points if p["id"] == pid))

        with patch.object(rp, "delete_point", delete):
            self.assertEqual(rp.prune(store, measured=False), [1, 2, 3])
        self.assertEqual([p["id"] for p in points], [4, 5])


class Mounts(unittest.TestCase):
    def test_top_mount_wins(self):
        t = Tree()
        path = t.write("mounts", PREVIEW_MOUNTS)
        self.assertEqual(rp.mount_fstype("/boot", path), "overlay")
        self.assertEqual(rp.mount_fstype("/boot/efi", path), "vfat")
        self.assertIsNone(rp.mount_fstype("/home", path))


if __name__ == "__main__":
    sys.exit(unittest.main())
