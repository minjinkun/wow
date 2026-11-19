#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sysroot="${WOW_SYSROOT:-${root}/.build/sysroot}"
downloads="${root}/.build/deb-cache"
packages=(pkgconf-bin libpkgconf3 libssl-dev libcap-dev libasound2-dev)

if ! command -v apt-get >/dev/null || ! command -v dpkg-deb >/dev/null; then
  echo "apt-get and dpkg-deb are required for the non-root dependency bootstrap" >&2
  exit 1
fi

mkdir -p "${downloads}" "${sysroot}"
for package in "${packages[@]}"; do
  if ! compgen -G "${downloads}/${package}_*.deb" >/dev/null; then
    (cd "${downloads}" && apt-get download "${package}")
  fi
done
for archive in "${downloads}"/*.deb; do
  dpkg-deb --extract "${archive}" "${sysroot}"
done

test -x "${sysroot}/usr/bin/pkgconf"
test -f "${sysroot}/usr/include/openssl/ssl.h"
test -f "${sysroot}/usr/include/sys/capability.h"
test -f "${sysroot}/usr/include/alsa/asoundlib.h"
echo "bootstrapped build dependencies: ${sysroot}"
