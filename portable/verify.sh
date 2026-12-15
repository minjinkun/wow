#!/usr/bin/env bash
set -euo pipefail

bundle_dir="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
archive_name="wow-runtime-x86_64-unknown-linux-gnu.tar.gz"

if command -v sha256sum >/dev/null 2>&1; then
  sha256=(sha256sum)
elif command -v shasum >/dev/null 2>&1; then
  sha256=(shasum -a 256)
else
  echo "sha256sum or shasum is required" >&2
  exit 1
fi

cd "${bundle_dir}"
"${sha256[@]}" --check "${archive_name}.sha256"
tar -tzf "${archive_name}" >/dev/null
echo "WOW USB package is valid."
