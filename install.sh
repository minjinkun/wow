#!/usr/bin/env bash
set -euo pipefail

repository="${WOW_GITHUB_REPOSITORY:-V4nity-dydx/wow}"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64 | Linux-amd64) asset="wow-linux-x86_64.tar.gz" ;;
  Linux-aarch64 | Linux-arm64) asset="wow-linux-aarch64.tar.gz" ;;
  *)
    echo "unsupported platform: $(uname -s) $(uname -m)" >&2
    exit 1
    ;;
esac

for command in curl sha256sum tar; do
  if ! command -v "${command}" >/dev/null; then
    echo "required command not found: ${command}" >&2
    exit 1
  fi
done

base_url="${WOW_RELEASE_BASE_URL:-https://github.com/${repository}/releases/latest/download}"
work_dir="$(mktemp -d)"
trap 'rm -rf -- "${work_dir}"' EXIT

curl -fsSL "${base_url}/${asset}" -o "${work_dir}/${asset}"
curl -fsSL "${base_url}/${asset}.sha256" -o "${work_dir}/${asset}.sha256"
(cd "${work_dir}" && sha256sum --check "${asset}.sha256")
tar -xzf "${work_dir}/${asset}" -C "${work_dir}"

if [[ ! -x "${work_dir}/scripts/install.sh" ]]; then
  echo "release archive does not contain scripts/install.sh" >&2
  exit 1
fi
"${work_dir}/scripts/install.sh" "$@"
