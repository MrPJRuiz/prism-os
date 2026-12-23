#!/bin/bash
# Run separately in fresh amd64 and i386 sid chroots. Translator is build-only.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
source_dir=$(realpath "${1:?source directory}")
mkdir "${2:?new build directory}"
cd "$2"
(cd "$source_dir"; grep -E '  (mesa_|spirv\.tar|headers\.tar)' "$here/sources.sha256" | sha256sum -c -)
dpkg-source -x "$source_dir/mesa_26.3.3-1.dsc" mesa
mkdir headers translator
tar -xf "$source_dir/headers.tar.gz" -C headers --strip-components=1
tar -xf "$source_dir/spirv.tar.gz" -C translator --strip-components=1
cd mesa
# The image uses the Vulkan, VA and Gallium drivers. Debian's optional
# Rusticl ICD requires the LLVM 22-specific tools and is not shipped here.
sed -i 's/^LLVM_VERSION = 22$/LLVM_VERSION = 23/;s/-Dgallium-rusticl=true/-Dgallium-rusticl=false/' debian/rules
sed -i '/^Package: mesa-opencl-icd$/,/^$/d; /libllvmspirvlib-\|llvm-spirv-/d' debian/control.in
sed -i '1s/26.3.3-1)/26.3.3-1+prismos1)/' debian/changelog
make -f debian/rules regen_control
apt-get -y --no-install-recommends build-dep ./
cd ..
apt-get -y --no-install-recommends install cmake
cmake -S translator -B translator/build -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr/local -DLLVM_DIR=/usr/lib/llvm-23/lib/cmake/llvm \
    -DLLVM_EXTERNAL_SPIRV_HEADERS_SOURCE_DIR="$PWD/headers" \
    -DLLVM_SPIRV_INCLUDE_TESTS=OFF -DBUILD_SHARED_LIBS=ON
cmake --build translator/build --parallel 3
cmake --install translator/build
ldconfig
pkg-config --modversion LLVMSPIRVLib
cd mesa
export DEB_BUILD_OPTIONS="nodoc nocheck noautodbgsym parallel=${JOBS:-6}"
dpkg-buildpackage -b -us -uc
for pkg in ../mesa-{libgallium,vulkan-drivers}_*.deb; do
    dpkg-deb -f "$pkg" Depends | grep -w libllvm23
done
