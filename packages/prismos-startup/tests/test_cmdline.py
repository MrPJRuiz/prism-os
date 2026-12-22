"""Exercise the manager's actual command-line parser without a reboot."""
from pathlib import Path
import subprocess
import tempfile
import unittest


class CommandLine(unittest.TestCase):
    def test_boot_modes(self):
        src = (Path(__file__).parents[1] / "src/main.c").read_text()
        parser = src.split("static const char *asked(void)", 1)[1].split("\n}", 1)[0]
        code = """#include <stdio.h>
#include <stdbool.h>
#include <string.h>
static const char *asked(void)""" + parser.replace("/proc/cmdline", "cmdline") + """
}
int main(void) {
    const char *how = asked();
    puts(how ? how : "(absent)");
}
"""
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run(["cc", "-Wall", "-Werror", "-x", "c", "-", "-o", "test"],
                           cwd=tmp, input=code, text=True, check=True)
            for line, expected in [
                ("quiet prismos.manager=always splash", "always"),
                ("prismos.manager=default", "default"),
                ("rootflags=subvol=@ prismos.manager=", ""),
                ("quiet prismos.manager", "(absent)"),
                ("prismos.manager2=always", "(absent)"),
                ("ro quiet", "(absent)"),
            ]:
                with self.subTest(line=line):
                    (Path(tmp) / "cmdline").write_text(line + "\n")
                    output = subprocess.check_output(["./test"], cwd=tmp, text=True)
                    self.assertEqual(output.rstrip("\n"), expected)


if __name__ == "__main__":
    unittest.main()
