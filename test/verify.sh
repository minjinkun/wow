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
desc="Guardian registry remains upstream instead of being marked removed"
check grep -Eq '^guardian_approval[[:space:]]+stable[[:space:]]+true$' <<<"${features}"

fake_dir="$(mktemp -d)"
trap 'rm -rf -- "${fake_dir}"; rm -f -- "${log:-}"' EXIT
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@"\n' > "${fake_dir}/codex"
chmod 755 "${fake_dir}/codex"

default_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off "${wow}" exec test)"
desc="launcher enables YOLO by default"
check grep -qx -- '--dangerously-bypass-approvals-and-sandbox' <<<"${default_args}"
profile_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_YOLO=0 "${wow}" exec test)"
desc="launcher enables the wow profile for runtime commands"
check bash -c 'grep -qx -- "--profile" <<<"$1" && grep -qx -- "wow" <<<"$1"' _ "${profile_args}"
optout_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off WOW_YOLO=0 "${wow}" exec test)"
desc="WOW_YOLO=0 disables the injected permission flag"
check bash -c '! grep -q -- "--dangerously-bypass-approvals-and-sandbox" <<<"$1"' _ "${optout_args}"
desc="explicit permissions suppress the default"
explicit_args="$(WOW_CODEX_BIN="${fake_dir}/codex" WOW_PROFILE=off "${wow}" --sandbox read-only test)"
check test "$(grep -c -- '--dangerously-bypass-approvals-and-sandbox' <<<"${explicit_args}" || true)" -eq 0
desc="remote execution is blocked by default"
check bash -c '! WOW_CODEX_BIN="$1" "$2" --remote unix:///tmp/test 2>/dev/null' _ "${fake_dir}/codex" "${wow}"
management_args="$(WOW_CODEX_BIN="${fake_dir}/codex" "${wow}" features list)"
desc="management commands do not receive runtime defaults"
check bash -c '! grep -Eq -- "--profile|--dangerously-bypass-approvals-and-sandbox" <<<"$1"' _ "${management_args}"

real="$(readlink -f "${wow}")"
real_dir="$(dirname "${real}")"
desc="patched codex binary sits next to the launcher"
check test -x "${real_dir}/codex"
desc="code-mode host sits next to the launcher"
check test -x "${real_dir}/codex-code-mode-host"

daemon_pids() { pgrep -f -- 'app-server( daemon|.*--managed-daemon)' | sort || true; }
before="$(daemon_pids)"
log="$(mktemp)"
script -qfec "timeout 10 env WOW_YOLO=0 WOW_PROFILE=off ${real}" /dev/null >"${log}" 2>&1 &
sleep 6
tui_pid="$(pgrep -nf -- "^${real_dir}/codex" || true)"
after="$(daemon_pids)"
wait || true

desc="TUI process started"
check test -n "${tui_pid}"
desc="TUI did not start or reuse another managed daemon"
check test "${before}" = "${after}"

exit "${fail}"
