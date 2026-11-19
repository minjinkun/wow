#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${root}/versions.env"

case "$(uname -m)" in
  x86_64 | amd64) release_target="x86_64-unknown-linux-gnu" ;;
  aarch64 | arm64) release_target="aarch64-unknown-linux-gnu" ;;
  *) echo "unsupported release architecture: $(uname -m)" >&2; exit 1 ;;
esac

dist_dir="${root}/dist/wow-${WOW_VERSION}-$(uname -m)"
release_dir="${WOW_RELEASE_DIR:-${root}/release}"
asset="wow-runtime-${release_target}.tar.gz"
if [[ ! -f "${dist_dir}/SHA256SUMS" ]]; then
  echo "missing build output: ${dist_dir} (run scripts/build.sh first)" >&2
  exit 1
fi
(cd "${dist_dir}" && sha256sum --check --quiet SHA256SUMS)

staging="$(mktemp -d "${root}/.build/release.XXXXXX")"
trap 'rm -rf -- "${staging}"' EXIT
mkdir -p "${staging}/profiles" "${staging}/prompts" "${staging}/scripts" "${release_dir}"
install -m 644 "${root}/versions.env" "${staging}/versions.env"
install -m 644 "${root}/profiles/wow.config.toml" "${staging}/profiles/wow.config.toml"
install -m 644 "${root}/prompts/system.md" "${staging}/prompts/system.md"
install -m 755 "${root}/scripts/install.sh" "${staging}/scripts/install.sh"
cp -a "${dist_dir}/." "${staging}/"

tar -C "${staging}" -czf "${release_dir}/${asset}" .
(cd "${release_dir}" && sha256sum "${asset}" > "${asset}.sha256")
echo "packaged: ${release_dir}/${asset}"
echo "checksum: ${release_dir}/${asset}.sha256"
