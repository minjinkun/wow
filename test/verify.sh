#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${root}/versions.env"

wow="${1:-${HOME}/.local/bin/wow}"
fail=0
check() {
  if "$@"; then
    echo "ok   ${desc}"
  else
    echo "FAIL ${desc}"
    fail=1
  fi
}

desc="version marker is ${WOW_VERSION}"
check grep -q "wow ${WOW_VERSION}" <<<"$("${wow}" --version)"

info="$("${wow}" --wow-info)"
desc="upstream commit is pinned"
check grep -q "upstream_commit=${UPSTREAM_COMMIT}" <<<"${info}"
desc="patch SHA is embedded"
check grep -Eq '^patch_sha256=[0-9a-f]{64}$' <<<"${info}"

features="$(WOW_YOLO=0 WOW_PROFILE=off "${wow}" features list)"
for name in cli_daybreak api_key_cyber_access_programs; do
  desc="Daybreak feature ${name} remains stable and enabled"
  check grep -Eq "^${name}[[:space:]]+stable[[:space:]]+true$" <<<"${features}"
done
desc="Guardian approval feature is disabled"
check grep -Eq '^guardian_approval[[:space:]]+stable[[:space:]]+false$' <<<"${features}"

fake_dir="$(mktemp -d)"
trap 'rm -rf -- "${fake_dir}"; rm -f -- "${log:-}"' EXIT
printf '#!/usr/bin/env bash\nif [[ "${WOW_TEST_DUMP_SYSTEM:-0}" == "1" ]]; then printf "system=%%s\\n" "${WOW_SYSTEM_PROMPT:-}"; fi\nif [[ "${WOW_TEST_DUMP_POLICY:-0}" == "1" ]]; then printf "managed=%%s\\n" "${WOW_MANAGED_REQUIREMENTS:-}"; fi\nprintf "%%s\\n" "$@"\n' > "${fake_dir}/codex"
chmod 755 "${fake_dir}/codex"

default_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off "${wow}" exec test)"
desc="launcher enables YOLO by default"
check grep -qx -- '--dangerously-bypass-approvals-and-sandbox' <<<"${default_args}"
policy_env="$(WOW_TEST_DUMP_POLICY=1 WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off "${wow}" exec test)"
desc="launcher disables managed requirements by default"
check grep -qx -- 'managed=0' <<<"${policy_env}"
policy_opt_in="$(WOW_TEST_DUMP_POLICY=1 WOW_MANAGED_REQUIREMENTS=1 WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off "${wow}" exec test)"
desc="launcher preserves the managed-requirements opt-in"
check grep -qx -- 'managed=1' <<<"${policy_opt_in}"
profile_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_YOLO=0 "${wow}" exec test)"
desc="launcher enables the wow profile for runtime commands"
check bash -c 'grep -qx -- "--profile" <<<"$1" && grep -qx -- "wow" <<<"$1"' _ "${profile_args}"
optout_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off WOW_YOLO=0 "${wow}" exec test)"
desc="WOW_YOLO=0 disables the injected permission flag"
check bash -c '! grep -q -- "--dangerously-bypass-approvals-and-sandbox" <<<"$1"' _ "${optout_args}"
desc="explicit permissions suppress the default"
explicit_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off "${wow}" --sandbox read-only test)"
check test "$(grep -c -- '--dangerously-bypass-approvals-and-sandbox' <<<"${explicit_args}" || true)" -eq 0
remote_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off WOW_YOLO=0 "${wow}" --remote unix:///tmp/test)"
desc="remote execution remains available"
check grep -qx -- '--remote' <<<"${remote_args}"

mkdir -p "${fake_dir}/config/wow"
printf 'security prompt sentinel\n' > "${fake_dir}/config/wow/system.md"
system_env="$(env -u WOW_SYSTEM_PROMPT XDG_CONFIG_HOME="${fake_dir}/config" WOW_TEST_DUMP_SYSTEM=1 WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off WOW_YOLO=0 "${wow}" exec test)"
desc="launcher loads the editable system prompt"
check grep -qx -- 'system=security prompt sentinel' <<<"${system_env}"
management_args="$(WOW_CODEX_BIN="${fake_dir}/codex" "${wow}" features list)"
desc="management commands do not receive runtime defaults"
check bash -c '! grep -Eq -- "--profile|--dangerously-bypass-approvals-and-sandbox" <<<"$1"' _ "${management_args}"

if command -v node >/dev/null && [[ -f "${root}/npm/bin/wow.js" ]]; then
  npm_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off node "${root}/npm/bin/wow.js" exec test)"
  desc="npm launcher enables the same YOLO default"
  check grep -qx -- '--dangerously-bypass-approvals-and-sandbox' <<<"${npm_args}"
  npm_policy_env="$(WOW_TEST_DUMP_POLICY=1 WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off node "${root}/npm/bin/wow.js" exec test)"
  desc="npm launcher disables managed requirements by default"
  check grep -qx -- 'managed=0' <<<"${npm_policy_env}"
  npm_optout_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off WOW_YOLO=0 node "${root}/npm/bin/wow.js" exec test)"
  desc="npm launcher honors WOW_YOLO=0"
  check bash -c '! grep -q -- "--dangerously-bypass-approvals-and-sandbox" <<<"$1"' _ "${npm_optout_args}"
fi

real="$(readlink -f "${wow}")"
real_dir="$(dirname "${real}")"
desc="patched codex binary sits next to the launcher"
check test -x "${real_dir}/codex"
desc="code-mode host sits next to the launcher"
check test -x "${real_dir}/codex-code-mode-host"

exit "${fail}"
