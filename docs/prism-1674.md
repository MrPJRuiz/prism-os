# Prism OS build 1674

Open Start and search for **On-screen keyboard**. The launcher now asks
KWin to show the keyboard. It selects Maliit when no input method is configured
and preserves an existing input method.

![On-screen keyboard in the Standard live session](prism/keyboard-1674.png)

Both [preview editions](https://updates.sysvoid.com/#preview) include
`xfonts-base`. This supplies the fixed font used by XTerm and UXTerm
on systems with those applications installed. Prism Terminal remains
the default.

## Verification

We booted the Standard and Offline images from `faf56592` in separate
UEFI QEMU/KVM guests with four CPUs, 5 GiB RAM, virtio graphics and no
network adapter. In each live session we opened the keyboard from Start,
launched Settings with Win+I and ran the following command in Terminal.
Both sessions returned the requested font.

```sh
xlsfonts -fn -misc-fixed-medium-r-semicondensed--13-120-75-75-c-60-iso10646-1
```

![Font lookup in the Offline live session](prism/font-1674.png)

Both images passed the embedded media check and signed reset manifest
verification. We verified the detached checksum signatures and compared
the full server copies against the SHA-256 checksums. These tests cover
live sessions only. We did not perform a fresh disk installation.
