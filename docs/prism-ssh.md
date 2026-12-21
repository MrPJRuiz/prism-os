# SSH and SFTP in Prism OS

Open **Settings → Privacy and security → Firewall → SSH settings**. A fresh installation has no active SSH listener. Set the connected network to Home only if you trust it. Public and unclassified networks block incoming SSH.

1. Select SSH key or the existing Prism account password. With keys, import the other computer’s Ed25519 public key (.pub) and give it a label. Keep private keys on the connecting computer.
2. Review the local accounts, port, network restriction and startup preference. Select **Enable SSH** and approve the administrator prompt. When connected to a Home network, copy the displayed command.
3. Choose **Apply changes** after editing access. To disable the listener use the SSH switch. Removing a key blocks future logins with that key. Existing connections can remain open.

SFTP initially shares the SSH port, accounts and credentials. File-only access forces internal SFTP and disables forwarding for that account. It uses existing filesystem permissions and does not confine users to their home directories. Disabling SFTP leaves shell users able to transfer data using shell commands. Password access applies to all allowed accounts. Root sign-in is blocked.

## Implementation and testing

The privileged firewall helper writes /etc/prismos/ssh.json, /etc/ssh/prism.conf, authorized public keys under /etc/ssh/prism-keys and a systemd override for ssh.service. Enabling it takes over SSH configuration. It does not merge existing sshd_config or per-user authorized_keys. Administrators with custom settings should review the override before using this feature.

The image builder expects out/ssh-pool on the host. In a Debian trixie amd64 environment with authenticated APT indexes, populate it from the repository root with the exact versions in the manifest.

```bash
mkdir -p out/ssh-pool
(
    cd out/ssh-pool
    while read -r hash file; do
        name=${file%%_*}
        version=${file#*_}
        version=${version%_amd64.deb}
        apt-get download "$name=${version//%3a/:}"
    done < ../../build/prism-next/ssh.sha256
    sha256sum -c ../../build/prism-next/ssh.sha256
)
python3 -B tools/test-prism-ssh.py
```

Refresh the manifest with the matching OpenSSH client and server package set when updating Debian inputs. If the bundled packages cannot be installed on an updated system, the helper uses the configured APT repositories.

For a VM smoke test, boot without external networking. Confirm SSH is off, enable on a trusted virtual network, check ssh.service and the firewall, and transfer a file through SFTP. Compare the downloaded file, verify file-only access rejects shell commands, then disable SFTP and check that a normal SSH account still works. Test the startup setting across a reboot.
