#!/usr/bin/env bash
set -euo pipefail

if [[ -t 2 && -z "${NO_COLOR:-}" ]]; then
  color_blue=$'\033[1;34m'
  color_green=$'\033[1;32m'
  color_dim=$'\033[2m'
  color_reset=$'\033[0m'
else
  color_blue=""
  color_green=""
  color_dim=""
  color_reset=""
fi

step() {
  printf '%s==>%s %s\n' "${color_blue}" "${color_reset}" "$1" >&2
}

done_step() {
  printf '%s  ✓%s %s\n' "${color_green}" "${color_reset}" "$1" >&2
}

download() {
  local url="$1"
  local output="$2"
  if [[ -t 2 ]]; then
    curl --fail --location --progress-bar "${url}" --output "${output}"
  else
    curl --fail --silent --show-error --location "${url}" --output "${output}"
  fi
}

download_quiet() {
  curl --fail --silent --show-error --location "$1" --output "$2"
}

repository="${WOW_GITHUB_REPOSITORY:-V4nity-dydx/wow}"
step "플랫폼과 필수 도구 확인"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64 | Linux-amd64) target="x86_64-unknown-linux-gnu" ;;
  Linux-aarch64 | Linux-arm64) target="aarch64-unknown-linux-gnu" ;;
  Darwin-x86_64) target="x86_64-apple-darwin" ;;
  Darwin-arm64) target="aarch64-apple-darwin" ;;
  *)
    echo "unsupported platform: $(uname -s) $(uname -m)" >&2
    exit 1
    ;;
esac
asset="wow-runtime-${target}.tar.gz"

for command in curl tar; do
  if ! command -v "${command}" >/dev/null; then
    echo "required command not found: ${command}" >&2
    exit 1
  fi
done
if command -v sha256sum >/dev/null; then
  sha256=(sha256sum)
elif command -v shasum >/dev/null; then
  sha256=(shasum -a 256)
else
  echo "required command not found: sha256sum or shasum" >&2
  exit 1
fi
done_step "$(uname -s) $(uname -m)"

base_url="${WOW_RELEASE_BASE_URL:-https://github.com/${repository}/releases/latest/download}"
work_dir="$(mktemp -d)"
trap 'rm -rf -- "${work_dir}"' EXIT

step "최신 wow 릴리스 다운로드"
printf '  %s%s%s\n' "${color_dim}" "${asset}" "${color_reset}" >&2
download "${base_url}/${asset}" "${work_dir}/${asset}"
download_quiet "${base_url}/${asset}.sha256" "${work_dir}/${asset}.sha256"
done_step "다운로드 완료"

step "SHA-256 무결성 검증"
(cd "${work_dir}" && "${sha256[@]}" --check --quiet "${asset}.sha256")
done_step "체크섬 일치"

step "릴리스 압축 해제"
tar -xzf "${work_dir}/${asset}" -C "${work_dir}"
done_step "압축 해제 완료"

if [[ ! -x "${work_dir}/scripts/install.sh" ]]; then
  echo "release archive does not contain scripts/install.sh" >&2
  exit 1
fi

step "로컬 설치 적용"
WOW_DIST_DIR="${work_dir}" "${work_dir}/scripts/install.sh" "$@"
done_step "wow 설치 완료"
