#!/bin/bash
# Exercise only the sysVoid channel in an isolated test session.
set -euo pipefail
channel=${1:?stable or beta}
[[ "$channel" == stable || "$channel" == beta ]]
tmp=$(mktemp -d)
chmod 755 "$tmp"
sed "s/^Suites: .*/Suites: $channel/" /etc/apt/sources.list.d/sysvoid.sources >"$tmp/sysvoid.sources"
if [ -d /archive/dists ]; then sed -i 's|^URIs: .*|URIs: file:/archive|' "$tmp/sysvoid.sources"; fi
opts=(-o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts="$tmp" -o Acquire::Retries=1)
export DEBIAN_FRONTEND=noninteractive
apt-get "${opts[@]}" update --error-on=any
apt-get "${opts[@]}" --no-remove -s upgrade > "$tmp/plan"
grep '^Inst ' "$tmp/plan"
if grep '^Inst ' "$tmp/plan"|grep -Ev '^Inst wildos-(report|run|winmode|winmode-runtime) .*sysvoid5'; then exit 1; fi
apt-get "${opts[@]}" --no-remove -y upgrade
apt-get "${opts[@]}" check
test -z "$(dpkg --audit)"
dpkg-query -W wildos-report wildos-winmode wildos-run
grep -Fxq 'Name=sysVoid OS guide' /usr/share/applications/org.wildos.guide.desktop
grep -Fq 'sysVoid OS guide.url' /usr/share/wildos/winmode/guest/guide.ps1
printf '#!/bin/sh\necho "$1"\n' >"$tmp/xdg-open"
chmod +x "$tmp/xdg-open"
for lang in en de fr es it pt pt-br nl pl cs sv ro hu el uk ru tr ja zh-cn zh-tw ko id vi hi ar; do
    folder="$lang/"
    if [ "$lang" = en ]; then folder=; fi
    url=$(PATH="$tmp:$PATH" LANGUAGE="$lang" wildos-help)
    test "$url" = "https://www.sysvoid.com/guide/$folder"
done
echo "PASS $channel"
