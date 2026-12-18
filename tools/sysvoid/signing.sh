key=packages/wildos-base/files/apt/sysvoid-archive.asc
export GNUPGHOME="$HOME/.local/share/sysvoid-archive"
fingerprint=$(gpg --batch --show-keys --with-colons "$key" | awk -F: '$1=="fpr"{print $10;exit}')
[[ $fingerprint =~ ^[A-F0-9]{40}$ ]]
sign() {
    pwsh.exe -NoProfile -NonInteractive -Command '$ErrorActionPreference="Stop"; $s=Import-Clixml "$env:LOCALAPPDATA\sysVoid\archive-key.xml"; [Console]::WriteLine([Net.NetworkCredential]::new("",$s).Password)' </dev/null | tr -d '\r' | gpg --batch --pinentry-mode loopback --passphrase-fd 0 --local-user "$fingerprint" --digest-algo SHA256 "$@"
}
