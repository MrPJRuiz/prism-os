#!/bin/bash
# Builds the Prism OS ISO into ./out using the builder container.
# --incremental reuses the last build (see build/incremental.sh).
# PRISMOS_CACHE names the volume or directory kept between builds.
# PRISMOS_WORK names the scratch volume: one per worktree, so a build never
# wipes another worktree's work.
#
# --packages builds only the packages this checkout changed from main
# (committed or not), never all of them by accident: a full package build
# takes every core for many minutes, and with several sessions at once it froze
# the PC. PRISMOS_ONLY="a b" names them instead; PRISMOS_ALL=1 builds everything
# (publishing with --full, and CI).
# Patched Debian rebuilds and the compiler cache are shared by every build on
# the PC (prismos-rebuilds, prismos-ccache), so a new worktree starts warm.
# PRISMOS_REBUILDS names another volume or directory for the rebuilds (CI's).
# PRISMOS_REBUILDS_FROM=https://updates.sysvoid.com/prism/prismos first fills it with the rebuilds
# already published there (tools/fetch-rebuilds.sh), so they aren't compiled;
# --fetch-rebuilds does only that and reports what a build would compile.
# PRISMOS_BUILD_MEMORY caps one build (10g by default): a build that needs more
# fails on its own instead of freezing every other build and VM.
#
# Builds on one PC take turns; PRISMOS_BUILD_SLOTS lets that many run at once
# (one by default). PRISMOS_PUBLISH=1 marks a publish, which has a slot of its
# own and so never waits behind a development build.
set -euo pipefail
cd "$(dirname "$0")"

# A worktree made from Windows records its git directory as a Windows path
# (gitdir: C:/...), which git under WSL cannot follow. Without git the patch
# counts below come out empty and the build misses the rebuild cache and
# compiles LibreOffice and the patched KDE libraries again for an hour.
if ! git rev-parse --git-dir >/dev/null 2>&1 && [ -f .git ] && command -v wslpath >/dev/null; then
    gitdir=$(sed -n 's/^gitdir: //p' .git | tr -d '\r')
    GIT_DIR=$(wslpath -u "$gitdir") GIT_WORK_TREE=$PWD
    export GIT_DIR GIT_WORK_TREE
fi
git rev-parse --git-dir >/dev/null 2>&1 || { echo "git cannot read this checkout, so the build would miss the rebuild cache." >&2; exit 1; }

# A local Beta checkout should use Beta packages even for an incremental ISO.
if [ -z "${PRISMOS_PACKAGES_CHANNEL:-}" ] && [ "$(git branch --show-current)" = beta ]; then
    export PRISMOS_PACKAGES_CHANNEL=beta
fi

if [ "${1:-}" = --packages ] && [ -z "${PRISMOS_ONLY+set}" ] && [ "${PRISMOS_ALL:-}" != 1 ]; then
    base=$(git merge-base HEAD origin/main 2>/dev/null || git merge-base HEAD main)
    # branding/ is copied into prismos-branding when it builds.
    PRISMOS_ONLY=$({ git diff --name-only "$base" -- packages branding assets/backgrounds/prism-idle assets/artwork/prism-blue-sky.png boot/prism; git ls-files --others --exclude-standard -- packages branding assets/backgrounds/prism-idle assets/artwork/prism-blue-sky.png boot/prism; } |
        awk -F/ '$1 == "branding" || $1 == "assets" || $1 == "boot" { print "prismos-branding"; next } NF > 2 { print $2 }' | sort -u | tr '\n' ' ')
    PRISMOS_ONLY=${PRISMOS_ONLY% }
    export PRISMOS_ONLY
    if [ -z "$PRISMOS_ONLY" ]; then
        echo "No Prism OS package differs from main here, so there is nothing to build."
        echo "Name packages with PRISMOS_ONLY=\"prismos-mail ...\", or set PRISMOS_ALL=1 for every package."
        exit 0
    fi
    echo "Building only what changed from main: $PRISMOS_ONLY"
fi
if [ "${PRISMOS_ALL:-}" = 1 ]; then unset PRISMOS_ONLY; fi

# One cache for every build on this PC: the Debian packages Prism OS patches
# (Calamares, KDE libraries) take many minutes to compile and are kept there by
# recipe, so a cache per worktree compiled them again for every agent. A path
# (CI's directory) is still honoured.
cache=${PRISMOS_CACHE:-prismos-cache}
case "$cache" in
    /*|./*|[A-Za-z]:*) ;;
    *) [ "$cache" = prismos-cache ] || echo "Using the shared prismos-cache volume, not $cache"; cache=prismos-cache ;;
esac

docker build -t prismos-builder build
mkdir -p out

# How many commits changed each set of patches Prism OS applies to a Debian
# package, for the +prismosN version of the rebuild (prismos_suffix in
# build/build.sh). Counted here because the builder has no git.
patch_counts=
for dir in build/patches/*/; do
    n=$(git rev-list --count HEAD -- "$dir") || { echo "Could not count the commits in $dir" >&2; exit 1; }
    patch_counts="$patch_counts $(basename "$dir")=$n"
done

# A volume name passes as it is; a directory is mounted by its full path.
rebuilds=${PRISMOS_REBUILDS:-prismos-rebuilds}
case "$rebuilds" in
    /*|./*) mkdir -p "$rebuilds" && rebuilds=$(cd "$rebuilds" && pwd) ;;
esac
if [ "${1:-}" = --fetch-rebuilds ] || [ -n "${PRISMOS_REBUILDS_FROM:-}" ]; then
    docker run --rm \
        -e PRISMOS_PATCH_COUNTS="$patch_counts" \
        -e PRISMOS_REBUILDS_FROM \
        -e PRISMOS_REBUILDS_PRUNE \
        -e GITHUB_ACTIONS \
        -v "$PWD":/src:ro \
        -v "$rebuilds":/rebuilds \
        prismos-builder bash /src/tools/fetch-rebuilds.sh
    if [ "${1:-}" = --fetch-rebuilds ]; then exit 0; fi
fi

# Keep i386 build dependencies out of the main ISO builder. Cache the
# verified package set by recipe rather than rebuilding for every image.
sql_mount=()
if [[ ${PRISMOS_PACKAGES_CHANNEL:-} = beta && ( ${1:-} != --packages || -z ${PRISMOS_ONLY:-} ||
      " ${PRISMOS_ONLY:-} " = *" prismos-mail "* || " ${PRISMOS_ONLY:-} " = *" prismos-sqlite "* ) ]]; then
    key=$(sha256sum tools/{build,package}-prism-sqlite.sh build/Dockerfile | sha256sum | cut -c1-20)
    sql_dir="$PWD/out/sqlite-beta/$key"
    mkdir -p "$sql_dir"
    (
        flock 9
        if ! (cd "$sql_dir" && sha256sum -c --quiet SHA256SUMS 2>/dev/null); then
            docker run --rm -e PRISMOS_PACKAGES_CHANNEL=beta -v "$PWD/tools:/tools:ro" \
                -v "$sql_dir:/result" prismos-builder bash /tools/build-prism-sqlite.sh /result
            (cd "$sql_dir" && sha256sum ./*.deb >SHA256SUMS)
        fi
    ) 9>"$sql_dir.lock"
    sql_mount=(-v "$sql_dir:/sqlite-beta:ro")
fi

# Never --privileged: that hands the container this PC's own devices, screens
# and disks included, and the right to restart it. Compiling needs nothing.
# An image needs to mount things inside its own root filesystem, which is
# what SYS_ADMIN is for; its /dev is still the container's own.
rights=()
if [ "${1:-}" != --packages ]; then
    rights=(--cap-add SYS_ADMIN --security-opt apparmor=unconfined)
fi
docker run --rm "${sql_mount[@]}" ${rights[@]+"${rights[@]}"} \
    --memory "${PRISMOS_BUILD_MEMORY:-10g}" --memory-swap "${PRISMOS_BUILD_MEMORY:-10g}" \
    -e PRISMOS_REVISION="${PRISMOS_REVISION:-}" \
    -e PRISMOS_PATCH_COUNTS="$patch_counts" \
    -e PRISMOS_ONLY \
    -e PRISMOS_PUBLISH \
    -e PRISMOS_PACKAGES_FROM \
    -e PRISMOS_PACKAGES_CHANNEL \
    -e PRISMOS_BUILD_SLOTS     -e PRISMOS_UPDATES_KEY \
    -e PRISMOS_CHECKOUT="$PWD" \
    -v "$PWD":/src:ro \
    -v "$PWD/out":/out \
    -v "${PRISMOS_WORK:-prismos-work}":/work \
    -v "$cache":/cache \
    -v "$rebuilds":/rebuilds \
    -v prismos-ccache:/ccache \
    prismos-builder bash /src/build/build.sh "$@"
