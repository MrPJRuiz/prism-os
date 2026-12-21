# Standard and Offline release media

Use fresh staging directories for every release. Both editions use the same
tested amd64 root, kernel, installer, firmware and boot files. Only Offline
carries the local repository and pinned compatibility tools.
The payload includes Valve's Steam Linux Runtime 4 archive alongside GE-Proton.
Refresh both from the same checkout. Media preparation verifies the runtime
checksum before packaging, and first login checks it again before extraction.

1. Mount the checkout at /src. In a disposable Debian 13 container with
   network access, copy the staged root's var/lib/dpkg/status to /tmp/status,
   its prismos-newer APT preferences into /etc/apt/preferences.d and its
   Valve keyring to /usr/share/keyrings/steam.gpg. Supply the verified NVIDIA
   Debian 13 archive keyring at /tmp/nvidia-debian13.gpg. Use an empty /payload.
2. Run `python3 /src/build/offline/fetch.py /payload` followed by
   `bash /src/build/offline/dependencies.sh "$kernel" /payload`. Set kernel
   to the exact image kernel release, including the architecture suffix.
3. In the isolated image builder, use a work directory with the staged
   system in root/ and the extracted hybrid ISO files in tree/. Run
   `bash /src/build/offline/stage.sh "$PWD/extra" /payload "$kernel"`.
   Clear-sign extra/usr/share/prism-offline/repo/Release with the Prism
   Archive key outside the builder and place InRelease alongside Release.
4. For each edition (standard and offline), run
   `bash /src/build/offline/media.sh "$PWD" "$edition" "$rev" prepare`.
   Use the eight-character revision of the staged system. Keep root and
   extra immutable after preparation because the offline copy uses hard links.
   Sign /out/$edition-reset.sha256 externally with a detached .sig signature.
5. Run the same media command with pack in place of prepare. It expects
   Prism's GRUB tools under /work/boottools and an export mount at /out.
   Verify both ISO checksums, sign each .iso.sha256 file separately and test
   offline boots before updating the preview links.

Repeat the disconnected Steam first-boot and Proton first-login tests for
each new dependency set. Recheck the latest driver branch, templates and
matching kernel headers together whenever the image kernel or GPU pins change.
Keep the normal online path for other drivers and kernel versions.
