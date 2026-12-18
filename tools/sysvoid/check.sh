#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p out/candidates
exec 9>out/candidates/check.lock
flock -n 9 || exit 0
exec >out/candidates/latest.log 2>&1
date -Ru
python3 -u tools/sysvoid/stage.py
