#!/bin/bash
# Read-only, run as root after boot. No motherboard, GPU or bus numbering assumptions.
set -euo pipefail
log=$(journalctl --no-pager -b -k -o cat)
if ! grep -q '^Linux version ' <<<"$log"; then
    echo "Boot log is incomplete. Cannot verify early firmware messages." >&2
    exit 2
fi
if grep -E 'Problem loading X\.509 certificate|Error adding keys to platform keyring|Invalid (7|10)-bit I2C address' <<<"$log"; then
    exit 1
fi
if grep -Fq 'Secure boot enabled' <<<"$log"; then
    grep -Eq '\[(integrity|confidentiality)\]' /sys/kernel/security/lockdown
    echo "Secure Boot and kernel lockdown active"
fi
echo "Firmware certificate and I2C boot checks passed"
