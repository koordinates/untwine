#!/bin/bash
# Runs in an amd64 container, and cross-compiles when TARGET_ARCH=arm64.
set -eux

export DEBIAN_FRONTEND=noninteractive

PACKAGES=(cmake)
CMAKE_ARGS=(-DLINUX=1)
if [ -n "${BUILDKITE_BUILD_NUMBER-}" ]; then
    CMAKE_ARGS+=("-DCPACK_DEBIAN_PACKAGE_RELEASE=${BUILDKITE_BUILD_NUMBER}")
fi

if [ "${TARGET_ARCH-}" = arm64 ]; then
    TRIPLET=aarch64-linux-gnu
    dpkg --add-architecture arm64
    # The repo's amd64 and arm64 libc6 have different changelogs, and dpkg won't
    # install both unless it skips them.
    echo 'path-exclude=/usr/share/doc/*' > /etc/dpkg/dpkg.cfg.d/no-docs
    PACKAGES+=(crossbuild-essential-arm64 pdal:arm64)

    # For the dpkg-shlibdeps that cpack runs.
    export DEB_HOST_ARCH=arm64

    CMAKE_ARGS+=(
        -DCMAKE_SYSTEM_NAME=Linux
        -DCMAKE_SYSTEM_PROCESSOR=aarch64
        "-DCMAKE_C_COMPILER=${TRIPLET}-gcc"
        "-DCMAKE_CXX_COMPILER=${TRIPLET}-g++"
        -DCPACK_DEBIAN_PACKAGE_ARCHITECTURE=arm64
    )
else
    PACKAGES+=(pdal)
fi

apt-get update -q
apt-get install -qy "${PACKAGES[@]}"

rm -rf build

cmake -B build -S . "${CMAKE_ARGS[@]}"
cmake --build build --parallel "${KX_BUILD_JOBS:-8}"
pushd build
cpack build -G DEB
file bin/untwine
dpkg-deb --info untwine_*.deb
popd
