#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${root}/versions.env"

install_profile=1
install_humanizer=1
for arg in "$@"; do
  case "${arg}" in
    --with-security-profile) install_profile=1 ;;
    --without-security-profile) install_profile=0 ;;
    --without-humanizer) install_humanizer=0 ;;
    --force-profile) ;;
    *) echo "unknown option: ${arg}" >&2; exit 2 ;;
  esac
done

absolute_path() {
  case "$1" in
    /*) printf '%s\n' "$1" ;;
    *) printf '%s/%s\n' "${PWD}" "$1" ;;
  esac
}

dist_dir="${WOW_DIST_DIR:-${root}/dist/wow-${WOW_VERSION}-$(uname -m)}"
bin_dir="$(absolute_path "${WOW_INSTALL_DIR:-${HOME}/.local/bin}")"
libexec_root="$(absolute_path "${WOW_LIBEXEC_DIR:-${HOME}/.local/libexec}")"

if command -v sha256sum >/dev/null; then
  sha256=(sha256sum)
elif command -v shasum >/dev/null; then
  sha256=(shasum -a 256)
else
  echo "sha256sum or shasum is required" >&2
  exit 1
fi

if [[ ! -f "${dist_dir}/SHA256SUMS" ]]; then
  echo "missing build output: ${dist_dir} (run scripts/build.sh first)" >&2
  exit 1
fi
(cd "${dist_dir}" && "${sha256[@]}" --check --quiet SHA256SUMS)

patch_sha256="$(sed -n "s/^PATCH_SHA256='\([^']*\)'$/\1/p" "${dist_dir}/BUILD_INFO")"
if [[ -z "${patch_sha256}" ]]; then
  echo "invalid BUILD_INFO" >&2
  exit 1
fi
bundle_sha256="$("${sha256[@]}" "${dist_dir}/SHA256SUMS" | awk '{print $1}')"
version_dir="${libexec_root}/wow-${WOW_VERSION}-${bundle_sha256:0:12}"
mkdir -p "${libexec_root}"
staging="$(mktemp -d "${libexec_root}/.wow-install.XXXXXX")"
trap 'rm -rf -- "${staging}"' EXIT

for file in codex codex-code-mode-host codex-exec-server wow; do
  install -m 755 "${dist_dir}/${file}" "${staging}/${file}"
done
for file in LICENSE NOTICE BUILD_INFO SHA256SUMS; do
  install -m 644 "${dist_dir}/${file}" "${staging}/${file}"
done
(cd "${staging}" && "${sha256[@]}" --check --quiet SHA256SUMS)

if [[ ! -d "${version_dir}" ]]; then
  mv "${staging}" "${version_dir}"
  trap - EXIT
fi
mkdir -p "${bin_dir}"
ln -sfn "${version_dir}/wow" "${bin_dir}/wow"

codex_home="$(absolute_path "${WOW_CODEX_HOME:-${CODEX_HOME:-${HOME}/.codex}}")"
wow_config_home="$(absolute_path "${WOW_CONFIG_HOME:-${XDG_CONFIG_HOME:-${HOME}/.config}/wow}")"
system_prompt_target="${wow_config_home}/system.md"
mkdir -p "${wow_config_home}"
if [[ -e "${system_prompt_target}" ]]; then
  echo "preserved system prompt: ${system_prompt_target}"
else
  install -m 600 "${root}/prompts/system.md" "${system_prompt_target}"
  echo "installed system prompt: ${system_prompt_target}"
fi

if [[ "${install_profile}" == "1" ]]; then
  profile_target="${codex_home}/wow.config.toml"
  mkdir -p "${codex_home}"
  install -m 600 "${root}/profiles/wow.config.toml" "${profile_target}"
  echo "installed profile: ${profile_target}"
fi

if [[ "${install_humanizer}" == "1" ]]; then
  plugin_env=(env WOW_YOLO=0 WOW_PROFILE=off)
  marketplaces="$("${plugin_env[@]}" "${bin_dir}/wow" plugin marketplace list)"
  if ! grep -q '^humanizer-kr-marketplace[[:space:]]' <<<"${marketplaces}"; then
    "${plugin_env[@]}" "${bin_dir}/wow" plugin marketplace add hjongc/humanizer-kr --ref "${HUMANIZER_REF}"
  fi
  if ! "${plugin_env[@]}" "${bin_dir}/wow" plugin add humanizer-kr@humanizer-kr-marketplace; then
    if ! find "${codex_home}" -path '*humanizer-kr*' -print -quit 2>/dev/null | grep -q .; then
      echo "failed to install humanizer-kr@${HUMANIZER_REF}" >&2
      exit 1
    fi
  fi
  echo "installed plugin: humanizer-kr@${HUMANIZER_REF}"
fi

echo "installed: ${version_dir}"
echo "entrypoint: ${bin_dir}/wow"
"${bin_dir}/wow" --version
"${bin_dir}/wow" --wow-info
