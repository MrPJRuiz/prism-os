"""Exercise the login frame without accessing a real display. Requires Pillow."""
import array
import os
from pathlib import Path
import runpy
import unittest
from unittest.mock import patch

from PIL import Image

helper = Path(__file__).resolve().parents[1] / "packages/prismos-branding/files/libexec/prism-login-frame"
frame = runpy.run_path(str(helper))
env = {"XDG_SEAT": "seat0", "XDG_SESSION_TYPE": "wayland", "XDG_VTNR": "2"}


class LoginFrame(unittest.TestCase):
    @patch.object(Path, "read_text", return_value="tty2\n")
    def test_session_guard(self, _):
        with patch.dict(os.environ, env):
            self.assertTrue(frame["active"]())
            for key, value in (("XDG_SEAT", "seat1"), ("XDG_SESSION_TYPE", "tty"), ("XDG_VTNR", "1")):
                with patch.dict(os.environ, {key: value}):
                    self.assertFalse(frame["active"]())

    def test_auto_login(self):
        with patch.dict(os.environ, env), patch.object(Path, "read_text", side_effect=["tty2", "640,480", "2560", "tty3"]), \
                patch.object(Path, "exists", return_value=True), patch("os.open") as device:
            with patch.object(Image, "open", return_value=Image.new("RGB", (10, 10))) as opened, \
                    patch("os.fdopen"), patch("fcntl.ioctl"):
                frame["paint"]()
                self.assertEqual([call.args[0].name for call in opened.call_args_list],
                                 ["greeting.png", "wave-12.png", "light.png"])
                device.assert_called_once_with("/dev/fb0", os.O_WRONLY)

    def test_output(self):
        for depth, last_vt, expected in [(32, "tty2", True), (16, "tty2", False), (32, "tty3", False)]:
            def screen_info(fd, op, values):
                self.assertEqual(op, 0x4600)
                values[:17] = array.array("I", [640, 480, 640, 480, 0, 0, depth, 0,
                                                 16, 8, 0, 8, 8, 0, 0, 8, 0])

            with self.subTest(depth=depth, vt=last_vt), patch.dict(os.environ, env), \
                    patch.object(Path, "read_text", side_effect=["tty2", "640,480", "2560", last_vt]), \
                    patch.object(Path, "exists", return_value=False), \
                    patch.object(Image, "open", return_value=Image.new("RGB", (640, 480))), \
                    patch("os.open", return_value=123) as device, patch("os.fdopen") as stream, \
                    patch("fcntl.ioctl", side_effect=screen_info):
                frame["paint"]()
                device.assert_called_once_with("/dev/fb0", os.O_WRONLY)
                write = stream.return_value.__enter__.return_value.write
                if expected:
                    write.assert_called_once()
                    self.assertEqual(len(write.call_args.args[0]), 640 * 480 * 4)
                else:
                    write.assert_not_called()


if __name__ == "__main__":
    unittest.main()
