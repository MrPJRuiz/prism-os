#!/bin/sh
# Runs the QML tests off screen against Files' own views, on stand-ins (mocks/)
# for the C++ types they import. Needs qmltestrunner and an installed
# wildos-ui; further arguments go to qmltestrunner, such as -import <dir>.
set -e
here=$(cd "$(dirname "$0")" && pwd)
module=$(mktemp -d)/WildOS/Files
mkdir -p "$module"
cp "$here"/../../qml/*.qml "$here"/../../qml/*.js "$here"/mocks/*.qml "$module/"
{
    echo "module WildOS.Files"
    for file in "$module"/*.qml; do
        type=$(basename "$file" .qml)
        if grep -q '^pragma Singleton' "$file"; then
            echo "singleton $type 1.0 $type.qml"
        else
            echo "$type 1.0 $type.qml"
        fi
    done
} > "$module/qmldir"
# minimal rather than offscreen, which ends every drag as it starts.
export QT_QPA_PLATFORM=minimal QT_QUICK_BACKEND=software
exec "${QMLTESTRUNNER:-qmltestrunner}" -import "${module%/WildOS/Files}" -input "$here" "$@"
