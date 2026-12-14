#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${root}/versions.env"

if [[ -n "${RUST_TOOLCHAIN:-}" && -z "${RUSTUP_TOOLCHAIN:-}" ]]; then
  export RUSTUP_TOOLCHAIN="${RUST_TOOLCHAIN}"
fi

patch_files=(
  "${root}/patches/wow.patch"
  "${root}/patches/guardian.patch"
  "${root}/patches/cyber-prompts.patch"
)
work_dir="${WOW_BUILD_DIR:-${root}/.build}"
source_dir="${work_dir}/src-${UPSTREAM_VERSION}-${PATCHSET_VERSION}"
target_dir="${work_dir}/target-${UPSTREAM_VERSION}"
dist_dir="${root}/dist/wow-${WOW_VERSION}-$(uname -m)"
binaries=(codex codex-code-mode-host codex-exec-server)

cargo_bin="${CARGO_BIN:-$(command -v cargo || true)}"
if [[ -z "${cargo_bin}" && -x "${HOME}/.cargo/bin/cargo" ]]; then
  cargo_bin="${HOME}/.cargo/bin/cargo"
fi
if [[ -z "${cargo_bin}" ]]; then
  echo "cargo not found; install Rust ${RUST_TOOLCHAIN} or set CARGO_BIN" >&2
  exit 1
fi
for patch_file in "${patch_files[@]}"; do
  if [[ ! -f "${patch_file}" ]]; then
    echo "missing patch: ${patch_file}" >&2
    exit 1
  fi
done

if ! command -v pkg-config >/dev/null || [[ ! -f /usr/include/openssl/ssl.h ]]; then
  "${root}/scripts/bootstrap-build-deps.sh"
  sysroot="${WOW_SYSROOT:-${root}/.build/sysroot}"
  multiarch="$(uname -m)-linux-gnu"
  export PKG_CONFIG="${sysroot}/usr/bin/pkgconf"
  export PKG_CONFIG_SYSROOT_DIR="${sysroot}"
  export PKG_CONFIG_PATH="${sysroot}/usr/lib/${multiarch}/pkgconfig:${sysroot}/usr/lib/pkgconfig:${sysroot}/usr/share/pkgconfig"
  export LD_LIBRARY_PATH="${sysroot}/usr/lib/${multiarch}:${LD_LIBRARY_PATH:-}"
  export LIBRARY_PATH="${sysroot}/usr/lib/${multiarch}:${LIBRARY_PATH:-}"
  export C_INCLUDE_PATH="${sysroot}/usr/include:${sysroot}/usr/include/${multiarch}:${C_INCLUDE_PATH:-}"
  export CFLAGS="-I${sysroot}/usr/include/${multiarch} ${CFLAGS:-}"
  export OPENSSL_INCLUDE_DIR="${sysroot}/usr/include"
  export OPENSSL_LIB_DIR="${sysroot}/usr/lib/${multiarch}"
fi

mkdir -p "${work_dir}"
if [[ ! -d "${source_dir}/.git" ]]; then
  git clone --filter=blob:none --no-checkout https://github.com/openai/codex.git "${source_dir}"
  git -C "${source_dir}" fetch --depth 1 origin "${UPSTREAM_COMMIT}"
  git -C "${source_dir}" checkout --detach "${UPSTREAM_COMMIT}"
fi

actual_commit="$(git -C "${source_dir}" rev-parse HEAD)"
if [[ "${actual_commit}" != "${UPSTREAM_COMMIT}" ]]; then
  echo "unexpected upstream checkout: ${actual_commit}" >&2
  echo "expected: ${UPSTREAM_COMMIT}" >&2
  exit 1
fi
git -C "${source_dir}" fetch --depth 1 origin "refs/tags/${UPSTREAM_TAG}:refs/tags/${UPSTREAM_TAG}"
tag_commit="$(git -C "${source_dir}" rev-list -n 1 "${UPSTREAM_TAG}")"
if [[ "${tag_commit}" != "${UPSTREAM_COMMIT}" ]]; then
  echo "upstream tag moved: ${UPSTREAM_TAG} -> ${tag_commit}" >&2
  exit 1
fi

for patch_file in "${patch_files[@]}"; do
  if git -C "${source_dir}" apply --check "${patch_file}" 2>/dev/null; then
    git -C "${source_dir}" apply "${patch_file}"
  elif ! git -C "${source_dir}" apply --reverse --check "${patch_file}" 2>/dev/null; then
    echo "source tree does not match patch: ${patch_file}" >&2
    exit 1
  fi
done

git -C "${source_dir}" diff --check
"${cargo_bin}" fmt --manifest-path "${source_dir}/codex-rs/Cargo.toml" --all --check

bin_args=()
for name in "${binaries[@]}"; do
  bin_args+=(--bin "${name}")
done

rustc_bin="${RUSTC_BIN:-$(command -v rustc || true)}"
if [[ -z "${rustc_bin}" && -x "${HOME}/.cargo/bin/rustc" ]]; then
  rustc_bin="${HOME}/.cargo/bin/rustc"
fi
if [[ -z "${rustc_bin}" ]]; then
  echo "rustc not found; install Rust ${RUST_TOOLCHAIN} or set RUSTC_BIN" >&2
  exit 1
fi
host_target="$(${rustc_bin} -vV | sed -n 's/^host: //p')"
case "${host_target}" in
  x86_64-unknown-linux-gnu | aarch64-unknown-linux-gnu) ;;
  *)
    echo "unsupported local build target: ${host_target}" >&2
    exit 1
    ;;
esac

v8_version="$(python3 "${source_dir}/.github/scripts/rusty_v8_bazel.py" resolved-v8-crate-version)"
v8_profile="ptrcomp_sandbox_release"
v8_release_url="https://github.com/openai/codex/releases/download/rusty-v8-v${v8_version}"
v8_dir="${work_dir}/rusty-v8-${v8_version}-${host_target}"
v8_archive_name="librusty_v8_${v8_profile}_${host_target}.a.gz"
v8_binding_name="src_binding_${v8_profile}_${host_target}.rs"
v8_checksums_name="rusty_v8_${v8_profile}_${host_target}.sha256"
v8_trusted_checksums="${source_dir}/third_party/v8/rusty_v8_${v8_version//./_}_release_manifests.sha256"
mkdir -p "${v8_dir}"

curl -fsSL "${v8_release_url}/${v8_checksums_name}" -o "${v8_dir}/${v8_checksums_name}.tmp"
expected_manifest_checksum="$(grep -F "  ${v8_checksums_name}" "${v8_trusted_checksums}" | cut -d ' ' -f 1)"
actual_manifest_checksum="$(sha256sum "${v8_dir}/${v8_checksums_name}.tmp" | cut -d ' ' -f 1)"
if [[ -z "${expected_manifest_checksum}" || "${actual_manifest_checksum}" != "${expected_manifest_checksum}" ]]; then
  echo "rusty_v8 checksum manifest verification failed" >&2
  exit 1
fi
mv "${v8_dir}/${v8_checksums_name}.tmp" "${v8_dir}/${v8_checksums_name}"

fetch_v8_asset() {
  local name="$1"
  if [[ ! -s "${v8_dir}/${name}" ]]; then
    curl -fsSL "${v8_release_url}/${name}" -o "${v8_dir}/${name}.tmp"
    mv "${v8_dir}/${name}.tmp" "${v8_dir}/${name}"
  fi
}
fetch_v8_asset "${v8_archive_name}"
fetch_v8_asset "${v8_binding_name}"
if ! (cd "${v8_dir}" && tr -d '\r' < "${v8_checksums_name}" | sha256sum --check -); then
  rm -f "${v8_dir}/${v8_archive_name}" "${v8_dir}/${v8_binding_name}"
  fetch_v8_asset "${v8_archive_name}"
  fetch_v8_asset "${v8_binding_name}"
  (cd "${v8_dir}" && tr -d '\r' < "${v8_checksums_name}" | sha256sum --check -)
fi

export RUSTY_V8_ARCHIVE="${v8_dir}/${v8_archive_name}"
export RUSTY_V8_SRC_BINDING_PATH="${v8_dir}/${v8_binding_name}"
CARGO_TARGET_DIR="${target_dir}" \
  "${cargo_bin}" build --manifest-path "${source_dir}/codex-rs/Cargo.toml" \
  --locked --release "${bin_args[@]}"

mkdir -p "${dist_dir}"
for name in "${binaries[@]}"; do
  install -m 755 "${target_dir}/release/${name}" "${dist_dir}/${name}"
done
if [[ "${WOW_STRIP_RELEASE:-1}" == "1" ]]; then
  strip_bin="${STRIP_BIN:-$(command -v strip || true)}"
  if [[ -z "${strip_bin}" ]]; then
    echo "strip not found; install binutils or set WOW_STRIP_RELEASE=0" >&2
    exit 1
  fi
  for name in "${binaries[@]}"; do
    "${strip_bin}" --strip-debug "${dist_dir}/${name}"
  done
fi
install -m 755 "${root}/bin/wow" "${dist_dir}/wow"
install -m 644 "${source_dir}/LICENSE" "${dist_dir}/LICENSE"
install -m 644 "${source_dir}/NOTICE" "${dist_dir}/NOTICE"

patch_sha256="$(sha256sum "${patch_files[@]}" | awk '{print $1}' | sha256sum | awk '{print $1}')"
printf '%s\n' \
  "WOW_VERSION='${WOW_VERSION}'" \
  "UPSTREAM_VERSION='${UPSTREAM_VERSION}'" \
  "UPSTREAM_TAG='${UPSTREAM_TAG}'" \
  "UPSTREAM_COMMIT='${UPSTREAM_COMMIT}'" \
  "PATCHSET_VERSION='${PATCHSET_VERSION}'" \
  "PATCH_SHA256='${patch_sha256}'" \
  > "${dist_dir}/BUILD_INFO"

(cd "${dist_dir}" && sha256sum codex codex-code-mode-host codex-exec-server wow LICENSE NOTICE BUILD_INFO > SHA256SUMS)
"${dist_dir}/codex" --version
"${dist_dir}/wow" --version
(cd "${dist_dir}" && sha256sum --check SHA256SUMS)
echo "built: ${dist_dir}"
