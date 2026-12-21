# NVIDIA 620.85.02 on Prism OS

This is a local upgrade for the Debian 13 amd64 desktop with NVIDIA's
620.70.10 open modules and Steam's i386 graphics libraries. NVIDIA published
[620.85.02](https://www.nvidia.com/en-us/drivers/details/289118/) before it
appeared in the Debian 13 CUDA repository. Prefer NVIDIA's packaged update
when available. The local revision `620.85.02-0prism1` sorts below
`620.85.02-1` so APT can replace it.

## Build

Run `tools/build-nvidia-620.85.02.py` with Python 3.11 or newer as an
ordinary user from a fresh working directory. Supply the absolute path to
the script. The machine must have the original 59 installed packages in
the APT cache, their NVIDIA repository metadata, GCC, curl, tar, bzip2,
and the headers for the running kernel. Allow several GB of temporary space.

The builder verifies the original Debian packages against APT metadata.
It uses NVIDIA's checksum-pinned full Linux archive, open kernel sources
and nvidia-settings sources. It keeps Debian's package relationships,
DKMS configuration, maintainer scripts and service integration. The
standalone installer only extracts files. Keep the resulting packages local.

## Deployment checks

Keep the old packages and a copy of the current initramfs for recovery.
Check `apt-get -s --no-remove install ./debs/*.deb` for a single upgrade
of all 59 packages without removals. Install the matching packages together.
Check `dpkg --audit`, `dkms status`, the module signatures and enrolled
key, the mode of nvidia-modprobe (0755), and the target of
`/usr/lib/gbm/nvidia-drm_gbm.so`. Regenerate the initramfs and arm Prism's
existing graphics trial by writing 0 to `/var/lib/prismos/graphics-driver/trial`.

Restart before launching new GPU applications. Check `nvidia-smi`, KWin's
renderer and both Steam Vulkan drawing tests after login. Settings continues
to follow the 620 series from the configured repository for fresh installs.
