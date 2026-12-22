#!/bin/bash
# In a disposable live session, as a regular user:
# bash tools/test-settings-pages.sh <packages/prismos-settings/qml/components/Pages.qml
# Pass the absolute path to a Settings binary to test a specific runtime.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sed -nE 's/^        "([^"]+)": .* (component|window|kcm): "([^"]+)".*/\1 \2 \3/p' >"$work/pages"
grep -qx 'home component HomePage' "$work/pages"
export QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export QML_IMPORT_TRACE=1
export work
export binary=${1:-prismos-settings}
# Use a fresh process and session bus for each route so slow pages cannot
# coalesce navigation events or mask an error on the following page.
check_page() {
    local name=$1 kind=$2 component=$3 status=0 log="$work/$1.log"
    export HOME="$work/$name" XDG_RUNTIME_DIR="$work/$name/runtime"
    mkdir -pm700 "$HOME" "$XDG_RUNTIME_DIR"
    dbus-run-session -- timeout -k 1 3 "$binary" --page "$name" >"$log" 2>&1 || status=$?
    if [[ $status != 124 ]]; then
        echo "$name exited early ($status)"
        tail "$log"
        return 1
    fi
    if grep -E '^(qml:|qrc:)|is not a type|TypeError:|ReferenceError:|QQmlApplicationEngine failed' "$log"; then
        echo "Failed $name"
        return 1
    fi
    if [[ $name == remotedesktop ]]; then
        if ! grep -Fq '/kcm_krdpserver/main.qml' "$log"; then
            echo "Remote Desktop did not load its sign-in panel"
            return 1
        fi
        echo "Loaded $name"
    elif [[ $kind != component ]]; then
        echo "Optional KDE module: $name ($component)"
    elif ! grep -Fq "/$component.qml" "$log"; then
        echo "Not observed: $name ($component)"
        case "$name" in startupdisk|edgewidgets|phone|mirroredfolders) ;; *) return 1 ;; esac
    else
        echo "Loaded $name"
    fi
}
export -f check_page
xargs -n3 -P"${JOBS:-4}" bash -ec 'check_page "$@"' _ <"$work/pages"
