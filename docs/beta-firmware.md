# Linux 7.4 Beta firmware compatibility

The Beta 3 build applies two patches before compiling the kernel. Both use
firmware data. Neither depends on a particular motherboard, GPU, bus number
or memory configuration. The patches do not write UEFI variables or edit
the firmware tables.

* The X.509 parser uses John Vrachnis's [December 2026 RFC, patch 1 of 2](https://lore.kernel.org/all/20261209-x509-obsolete-akid-v1-1-508e015502b6@gmail.com/).
  When a certificate has no modern authority key identifier (2.5.29.35),
  it can use the key identifier from the older extension (2.5.29.1).
  This distinguishes a self-issued certificate signed by a different key
  from a self-signed certificate. The patch is a proposal under review.
  Recheck upstream status before a kernel rebase or Stable promotion.
* ACPI resource lookup skips the 0xffff bus reference on MSFT8000 devices.
  A valid address on the same device type still registers. An invalid
  address on an unrelated device still produces a diagnostic.

## Testing

Run `sudo bash build/offline/check-firmware.sh` on a booted system with
the early kernel journal available. This checks for the original errors
and verifies lockdown when the kernel reports Secure Boot enabled. Absence
of a warning alone cannot prove that a machine contains an affected device.

For regression testing, use a disposable x86-64 builder with QEMU, acpica-tools,
cpio, a static C toolchain and a built kernel with ACPI, I2C, serial console
and module support. Run the following before discarding its build key.

```sh
bash tools/tests/firmware/run.sh /path/to/built/linux-7.4 /path/to/public-certs/*.der
```

Use public DER samples only. With no certificate arguments the test covers
I2C alone. The fixture boots isolated Q35 and i440FX guests with a synthetic
ACPI bus and a signed test adapter that performs no physical I/O. It loads
certificate samples into the guest process keyring. These are parser tests.
Real Secure Boot and platform keyring loading require separate validation.

On December 22, the live Beta PC booted twice with Secure Boot and integrity
lockdown active. The kernel loaded both affected Gigabyte certificates and
the controller remained present. Both DDR5 sensors returned temperatures.
The PC uses a separate kernel release suffix for its existing driver profile.
The installer uses the general Debian amd64 configuration. The signed Debian
fallback is unchanged and can still report the original firmware warnings.
