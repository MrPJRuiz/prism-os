"""Exercise the manager's actual command-line parser without a reboot."""
from pathlib import Path
import subprocess
import tempfile
import unittest


class CommandLine(unittest.TestCase):
    def test_animation_preserves_first_arrow(self):
        src = Path(__file__).parents[1] / "src"
        code = r"""
#include "keys.c"
#include <assert.h>
int main(void) {
    int pipefd[2];
    assert(pipe(pipefd) == 0);
    struct sm_keys keys = {.fd = pipefd[0]};
    assert(!sm_keys_pending(&keys, 1));
    assert(write(pipefd[1], "\033[C", 3) == 3);
    assert(sm_keys_pending(&keys, 0));
    char ch[8];
    assert(sm_keys_read(&keys, 0, ch, sizeof ch) == SK_RIGHT);
    assert(!sm_keys_pending(&keys, 0));
}
"""
        with tempfile.TemporaryDirectory() as tmp:
            flags = subprocess.check_output(["pkg-config", "--cflags", "cairo"], text=True)
            subprocess.run(["cc", "-D_GNU_SOURCE", "-I", str(src.resolve()), *flags.split(),
                            "-x", "c", "-", "-o", "keys"], cwd=tmp, input=code,
                           text=True, check=True)
            subprocess.run(["./keys"], cwd=tmp, check=True)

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
