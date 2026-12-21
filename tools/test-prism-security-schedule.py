"""Offline policy checks. Never invoke the installer or network."""
import os
from pathlib import Path
import runpy
import subprocess
from tempfile import TemporaryDirectory
from unittest.mock import Mock, patch

helper = Path(__file__).resolve().parents[1] / "packages/prismos-settings/data/updates-background"
install = runpy.run_path(str(helper))["install"]
with TemporaryDirectory() as tmp:
    flag = Path(tmp, "auto")
    for security, prism in [(False, False), (True, False), (False, True), (True, True)]:
        if prism:
            flag.touch()
        else:
            flag.unlink(missing_ok=True)
        for pause, game in [(False, [False, False]), (True, []), (False, [True]), (False, [False, True])]:
            run = Mock(return_value=subprocess.CompletedProcess([], 0))
            with patch.dict(install.__globals__, RUN_DIR=tmp, AUTO_INSTALL=str(flag),
                            paused=lambda: pause, gaming=Mock(side_effect=game),
                            apt_value=lambda key: str(int(security)), versions=dict,
                            subprocess=Mock(run=run)):
                assert install() == 0
            calls = [c for c in run.call_args_list if c.args[0] == ["unattended-upgrade"]]
            expected = (security or prism) and not pause and not any(game)
            assert len(calls) == int(expected)
            if expected:
                config = subprocess.check_output(["apt-config", "dump"], text=True,
                                                 env=calls[0].kwargs["env"])
                rules = [x for x in config.splitlines() if x.startswith(
                    ("Unattended-Upgrade::Origins-Pattern::", "Unattended-Upgrade::Allowed-Origins::"))]
                assert len(rules) == int(security) + int(prism), rules
                assert ("label=Debian-Security" in str(rules)) == security
                assert ("site=updates.sysvoid.com" in str(rules)) == prism
                assert 'Unattended-Upgrade::Automatic-Reboot "false";' in config
print("16 scheduling and origin checks passed")
