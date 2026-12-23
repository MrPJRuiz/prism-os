"""Run inside a Beta root. Fail while Debian Plasma 6.3 packages remain."""

import re
import subprocess
import sys

# Match source packages, including their library and data packages. Other
# projects can also have a 6.3 release, so don't select by version alone.
PLASMA = set("""
bluedevil breeze breeze-gtk drkonqi flatpak-kcm kactivitymanagerd kde-cli-tools
kde-gtk-config kde-spectacle kdecoration kdeplasma-addons kglobalacceld
kinfocenter kpipewire krdp kscreen kscreenlocker ksystemstats kwallet-pam
kwayland kwayland-integration kwin layer-shell-qt libkscreen libksysguard
libplasma milou ocean-sound-theme oxygen-sounds plasma-activities
plasma-activities-stats plasma-desktop plasma-disks plasma-integration
plasma-nm plasma-pa plasma-systemmonitor plasma-thunderbolt plasma-workspace
plasma5support polkit-kde-agent-1 powerdevil qqc2-breeze-style sddm-kcm
systemsettings xdg-desktop-portal-kde
""".split())


def main():
    fields = r"${db:Status-Status}\t${binary:Package}\t${source:Package}\t${source:Version}\t${Pre-Depends},${Depends}\n"
    output = subprocess.check_output(["dpkg-query", "-W", "-f=" + fields], text=True)
    legacy = {}
    dependencies = {}
    for line in output.splitlines():
        status, binary, source, version, depends = line.split("\t")
        if status != "installed":
            continue
        if source in PLASMA and re.match(r"^(?:\d+:)?6\.3(?:\.|$)", version):
            legacy[binary] = version
        dependencies[binary] = set(re.findall(r"(?:^|[,|])\s*([a-z0-9.+-]+)", depends))

    if "prism-plasma68" not in dependencies:
        sys.exit("Expected a Prism Beta root with prism-plasma68 installed")
    subprocess.run(["apt-get", "check"], check=True)
    if not legacy:
        print("No installed packages from the tracked Plasma 6.3 sources")
        return

    print(f"{len(legacy)} installed Plasma 6.3 packages")
    for name, version in sorted(legacy.items()):
        print(name, version)
    names = {name.split(":")[0] for name in legacy}
    print("Dependencies mentioning these packages (including alternatives)")
    for name, deps in sorted(dependencies.items()):
        if name not in legacy and names & deps:
            print(name, "->", *sorted(names & deps))
    sys.stdout.flush()
    # Never perform a removal. Even a successful simulation can remove apps.
    result = subprocess.run(["apt-get", "--simulate", "remove", *sorted(legacy)])
    if result.returncode:
        sys.exit("APT cannot resolve removal of the remaining Plasma 6.3 packages")
    sys.exit("Plasma 6.3 remains installed. Review simulated removals before proceeding.")


if __name__ == "__main__":
    main()
