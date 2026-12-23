"""Run the real menu loop with a virtual clock and no disk or EFI operations."""
from pathlib import Path
import subprocess
import tempfile
import unittest


class Countdown(unittest.TestCase):
    def test_timed_and_interrupted_boot(self):
        src = Path(__file__).parents[1].resolve() / "src"
        main = (src / "main.c").read_text()
        loop = main[main.index("static void run(bool counting)"):]
        loop = loop[:loop.index("\n}") + 2]
        code = r"""
#include "sm.h"
#include <assert.h>
#include <stdio.h>
#include <math.h>
#include <stddef.h>
static struct sm_config config;
static struct sm_ui ui;
static int ms, draws, alternate, user_input;
#define screen NULL
#define keys NULL
#define env NULL
#define sm_env_save(e) ((void)0)
#define sm_screen_ready_at(s) 0.2
#define block_count() 0
#define find_targets() assert(0)
#define uncount_start() assert(0)
#define set_default(t) assert(0)
#define restore_points() assert(0)
#define allow_target(t) 1
#define start_other(t,p) do { alternate = (t)->kind; return; } while (0)
#define message(...) assert(0)
#define leave(x) assert(0)
#define allowed(...) 0
#define sm_efi_request_firmware_setup() 0
static double now(void) { return ms / 1000.; }
static void draw(void) {
    if (!draws++) {
        assert(ms == 0);
        assert(ui.countdown == config.wait);
    }
}
enum sm_key sm_keys_read(struct sm_keys *keys_arg, int timeout, char *ch, int size) {
    ms += timeout;
    assert(ms < 35000);
    if (!user_input && ms == 400) return SK_OTHER;
    if (!user_input && ms == 500) return SK_CHAR;
    if (user_input && ms == 500) return SK_RIGHT;
    if (user_input && ms > 6000) {
        assert(ui.countdown < 0);
        return SK_ENTER;
    }
    return SK_NONE;
}
""" + loop + r"""
int main(void) {
    int times[] = {3,5,10,15,30};
    ui.count = 2;
    ui.targets[0].kind = K_PRISMOS;
    ui.targets[1].kind = K_WINDOWS;
    for (int i = 0; i < 5; i++) {
        ms = draws = alternate = 0;
        config.wait = times[i];
        ui.default_index = ui.selected = i % 2;
        run(true);
        assert(ms == 200 + 1000 * config.wait);
        assert(alternate == ui.targets[i % 2].kind);
        assert(draws == config.wait);
    }
    config.wait = 5;
    ui.default_index = ui.selected = ms = draws = alternate = 0;
    user_input = 1;
    run(true);
    assert(alternate == K_WINDOWS && ms > 6000);
}
"""
        with tempfile.TemporaryDirectory() as tmp:
            flags = subprocess.check_output(["pkg-config", "--cflags", "cairo"], text=True)
            subprocess.run(["cc", "-I", str(src), *flags.split(), "-x", "c", "-", "-lm",
                            "-o", "timer"], cwd=tmp, input=code, text=True, check=True)
            subprocess.run(["./timer"], cwd=tmp, timeout=5, check=True)
