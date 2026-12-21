# Prism OS build 1671 boot verification

[Watch six seconds of the Standard VM greeting](https://sysvoid.com/updates/prism/preview/5bda0271/Prism-Boot.mp4)

Both amd64 images from revision `5bda0271` passed the embedded media check,
signed reset manifest verification and SHA-256 comparison. We verified the
detached checksum signatures with the Prism archive key.

## Live boot

Both QEMU/KVM guests used UEFI, virtio graphics, four virtual CPUs, 5 GiB
of memory and no network adapter. Both showed the Sysvoid pair sitting
on a prism against black. Comparing successive frames confirmed the wave
in each guest. Both reached the Prism Idle desktop.

- Standard used the matching kernel and initramfs with a temporary serial
  debug shell for service checks. The debug option was confined to this test.
- Offline booted through the ISO's own GRUB menu with no command line changes.

The VM display briefly went black during the graphics handoff. The greeting
returned and faded into the desktop. In Standard, the Num Lock indicator
briefly appeared during the fade. The linked excerpt shows the initial wave.
These tests covered live startup. Physical hardware, disk installation and
an actual encrypted disk unlock were outside this run.

## Configuration warning

The generic live initramfs omitted the gaming profile's process tracing
override. Early boot applied Yama level 3, which [cannot be changed until
reboot](https://docs.kernel.org/admin-guide/LSM/Yama.html). The live system
then failed to apply the selected level 1.

Dracut now includes `/etc/sysctl.d/30_security-misc_ptrace-disable.conf`
when present. Systems without that override keep the distribution default.
In the Standard guest the journal showed successful completion of
`systemd-sysctl.service` both before and after the root switch.
`/proc/sys/kernel/yama/ptrace_scope` read `1` and `systemctl --failed`
reported zero failed units.
