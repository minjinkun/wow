#!/usr/bin/env bash
set -euo pipefail

bundle_dir="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
archive_name="wow-runtime-x86_64-unknown-linux-gnu.tar.gz"
archive="${bundle_dir}/${archive_name}"
checksum="${archive}.sha256"

online_plugins=0
forward_args=()
for arg in "$@"; do
  case "${arg}" in
    --online-plugins) online_plugins=1 ;;
    --without-security-profile | --with-security-profile | --force-profile)
      forward_args+=("${arg}")
      ;;
    -h | --help)
      cat <<'EOF'
Usage: bash install.sh [OPTIONS]

Installs the bundled WOW runtime without downloading build artifacts.

Options:
  --online-plugins             Also install humanizer-kr (network required)
  --without-security-profile  Do not install ~/.codex/wow.config.toml
  -h, --help                   Show this help
EOF
      exit 0
      ;;
    *)
      echo "unknown option: ${arg}" >&2
      exit 2
      ;;
  esac
done

if [[ "$(uname -s)" != "Linux" ]]; then
  echo "This bundle supports Linux and WSL only: $(uname -s)" >&2
  exit 1
fi
case "$(uname -m)" in
  x86_64 | amd64) ;;
  *)
    echo "This USB bundle supports x86_64 only: $(uname -m)" >&2
    exit 1
    ;;
esac

for command in tar mktemp; do
  if ! command -v "${command}" >/dev/null 2>&1; then
    echo "required command not found: ${command}" >&2
    exit 1
  fi
done
if command -v sha256sum >/dev/null 2>&1; then
  sha256=(sha256sum)
elif command -v shasum >/dev/null 2>&1; then
  sha256=(shasum -a 256)
else
  echo "required command not found: sha256sum or shasum" >&2
  exit 1
fi

if [[ ! -f "${archive}" || ! -f "${checksum}" ]]; then
  echo "USB bundle is incomplete: ${archive_name}" >&2
  exit 1
fi

printf '==> Verifying USB package\n'
(cd "${bundle_dir}" && "${sha256[@]}" --check --quiet "${archive_name}.sha256")
printf '  OK: SHA-256 matched\n'

work_dir="$(mktemp -d "${TMPDIR:-/tmp}/wow-usb-install.XXXXXX")"
cleanup() {
  rm -rf -- "${work_dir}"
}
trap cleanup EXIT

printf '==> Extracting WOW\n'
tar -xzf "${archive}" -C "${work_dir}"
if [[ ! -f "${work_dir}/scripts/install.sh" ]]; then
  echo "invalid WOW archive: scripts/install.sh is missing" >&2
  exit 1
fi

install_args=("${forward_args[@]}")
if [[ "${online_plugins}" != "1" ]]; then
  install_args+=(--without-humanizer)
fi

printf '==> Installing WOW for %s\n' "${USER:-$(id -un)}"
WOW_DIST_DIR="${work_dir}" bash "${work_dir}/scripts/install.sh" "${install_args[@]}"

wow_bin="${HOME}/.local/bin/wow"
if [[ ! -x "${wow_bin}" ]]; then
  echo "installation finished but entrypoint is missing: ${wow_bin}" >&2
  exit 1
fi

printf '\nWOW installation completed.\n'
"${wow_bin}" --version
printf '\nNext steps:\n'
printf '  1. %s login\n' "${wow_bin}"
printf '  2. %s\n' "${wow_bin}"
if [[ ":${PATH}:" != *":${HOME}/.local/bin:"* ]]; then
  printf '\nAdd WOW to this shell:\n'
  printf '  export PATH="$HOME/.local/bin:$PATH"\n'
fi
printf '\nWarning: WOW uses full-access/YOLO mode by default.\n'
printf 'Use WOW_YOLO=0 wow to disable that default.\n'
