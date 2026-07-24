#!/usr/bin/env bash
set -euo pipefail

readonly ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
readonly CLI="${ROOT_DIR}/clash"
readonly TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/clash-cli-test.XXXXXXXX")"
readonly CALLS="${TEST_DIR}/calls"
trap 'rm -rf -- "$TEST_DIR"' EXIT

passes=0

fail() {
    printf 'not ok - %s\n' "$1" >&2
    exit 1
}

pass() {
    passes=$((passes + 1))
    printf 'ok - %s\n' "$1"
}

assert_contains() {
    local value="$1"
    local expected="$2"
    local description="$3"
    [[ "$value" == *"$expected"* ]] || fail "$description"
    pass "$description"
}

assert_calls() {
    local expected="$1"
    local description="$2"
    local actual
    actual="$(<"$CALLS")"
    [[ "$actual" == "$expected" ]] || {
        printf 'expected calls:\n%s\nactual calls:\n%s\n' "$expected" "$actual" >&2
        fail "$description"
    }
    pass "$description"
}

make_stub() {
    local path="$1"
    local label="$2"
    printf '%s\n' \
        '#!/usr/bin/env bash' \
        "printf '${label}:%s\\n' \"\$*\" >>\"\$CLASH_TEST_CALLS\"" >"$path"
    chmod 0755 "$path"
}

configure_stub="${TEST_DIR}/configure"
doctor_stub="${TEST_DIR}/doctor"
dashboard_stub="${TEST_DIR}/dashboard"
install_stub="${TEST_DIR}/install"
connectivity_stub="${TEST_DIR}/connectivity"
shell_integration_stub="${TEST_DIR}/shell-integration"
runtime_stub="${TEST_DIR}/runtime"
start_stub="${TEST_DIR}/start"
restart_stub="${TEST_DIR}/restart"
shutdown_stub="${TEST_DIR}/shutdown"
selector_stub="${TEST_DIR}/selector"
shell_stub="${TEST_DIR}/shell"
config_file="${TEST_DIR}/config.yaml"
log_file="${TEST_DIR}/mihomo.log"
make_stub "$configure_stub" "configure"
make_stub "$dashboard_stub" "dashboard"
make_stub "$install_stub" "install"
make_stub "$connectivity_stub" "connectivity"
make_stub "$shell_integration_stub" "shell-integration"
make_stub "$runtime_stub" "runtime"
make_stub "$start_stub" "start"
make_stub "$restart_stub" "restart"
make_stub "$shutdown_stub" "shutdown"
make_stub "$selector_stub" "selector"
printf '%s\n' \
    '#!/usr/bin/env bash' \
    'printf "doctor:%s:%s\n" "${DOCTOR_ALLOW_MISSING_MIHOMO:-0}" "$*" >>"$CLASH_TEST_CALLS"' \
    >"$doctor_stub"
chmod 0755 "$doctor_stub"
printf '%s\n' \
    '#!/usr/bin/env bash' \
    'printf "shell:%s|%s\n" "$http_proxy" "$all_proxy" >>"$CLASH_TEST_CALLS"' \
    >"$shell_stub"
chmod 0755 "$shell_stub"
printf '%s\n' 'proxies: []' >"$config_file"
printf '%s\n' 'first line' 'last line' >"$log_file"

run_cli() {
    CLASH_TEST_CALLS="$CALLS" \
    CLASH_CONFIGURE_SCRIPT="$configure_stub" \
    CLASH_DOCTOR_SCRIPT="$doctor_stub" \
    CLASH_DASHBOARD_SCRIPT="$dashboard_stub" \
    CLASH_INSTALL_SCRIPT="$install_stub" \
    CLASH_CONNECTIVITY_SCRIPT="$connectivity_stub" \
    CLASH_SHELL_INTEGRATION_SCRIPT="$shell_integration_stub" \
    CLASH_RUNTIME_SCRIPT="$runtime_stub" \
    CLASH_START_SCRIPT="$start_stub" \
    CLASH_RESTART_SCRIPT="$restart_stub" \
    CLASH_SHUTDOWN_SCRIPT="$shutdown_stub" \
    CLASH_SELECTOR_SCRIPT="$selector_stub" \
    MIHOMO_BINARY="/bin/true" \
    MIHOMO_CONFIG="$config_file" \
    MIHOMO_LOG="$log_file" \
    "$CLI" "$@"
}

bash -n "$CLI"
pass "CLI has valid Bash syntax"

output="$(run_cli help)"
assert_contains "$output" "init --config FILE" "help documents local config initialization"
assert_contains "$output" 'eval "$(clash env)"' "help documents eval-able environment"

: >"$CALLS"
run_cli start >/dev/null
assert_calls "start:" "start delegates to the safe start workflow"

: >"$CALLS"
run_cli init 'https://example.invalid/sub?token=secret' >/dev/null
assert_calls $'configure:subscription https://example.invalid/sub?token=secret\ndoctor:1:\nstart:\nconnectivity:\ndashboard:' \
    "subscription init configures, validates, starts, and shows dashboard guidance"

: >"$CALLS"
run_cli init --config '/tmp/profile with spaces.yaml' >/dev/null
assert_calls $'configure:config /tmp/profile with spaces.yaml\ndoctor:1:\nstart:\nconnectivity:\ndashboard:' \
    "local init preserves a path with spaces and shows dashboard guidance"

: >"$CALLS"
run_cli status >/dev/null
assert_calls $'runtime:health\nselector:status' \
    "status combines runtime health and node status"

: >"$CALLS"
run_cli stop >/dev/null
assert_calls "shutdown:" "stop delegates to shutdown wrapper"

: >"$CALLS"
run_cli restart >/dev/null
assert_calls "restart:" "restart delegates to restart wrapper"

: >"$CALLS"
run_cli menu >/dev/null
assert_calls "selector:menu" "menu delegates to selector"

: >"$CALLS"
run_cli mode global >/dev/null
assert_calls "selector:mode global" "mode delegates to selector"

: >"$CALLS"
run_cli switch 'hong kong' PROXY >/dev/null
assert_calls "selector:switch hong kong PROXY" \
    "switch preserves fuzzy query and group"

: >"$CALLS"
run_cli test --url 'https://example.invalid/generate_204' >/dev/null
assert_calls "connectivity:--url https://example.invalid/generate_204" \
    "test delegates to connectivity check"

: >"$CALLS"
run_cli shell-init --shell bash >/dev/null
assert_calls "shell-integration:install --shell bash" \
    "shell-init installs user-level integration"

: >"$CALLS"
run_cli version >/dev/null
assert_calls "runtime:version" "version delegates to runtime"

output="$(CLASH_HTTP_PROXY='http://127.0.0.1:17890' run_cli env)"
assert_contains "$output" 'export http_proxy=http://127.0.0.1:17890' \
    "env emits the configured HTTP proxy"
(
    unset http_proxy
    eval "$output"
    [[ "$http_proxy" == "http://127.0.0.1:17890" ]]
) || fail "env output can be evaluated"
pass "env output can be evaluated"

on_notice="${TEST_DIR}/on-notice"
output="$(run_cli on 2>"$on_notice")"
assert_contains "$output" "export http_proxy=" "on emits eval-able proxy exports"
assert_contains "$(<"$on_notice")" 'eval "$(clash env)"' \
    "on explains how to modify the parent shell"

output="$(run_cli off)"
assert_contains "$output" "unset http_proxy" "off emits proxy cleanup"

: >"$CALLS"
CLASH_SHELL="$shell_stub" run_cli shell
assert_calls "shell:http://127.0.0.1:7890|socks5h://127.0.0.1:7891" \
    "shell starts a child process with proxy variables"

output="$(run_cli logs)"
assert_contains "$output" "last line" "logs reads the configured log"

: >"$CALLS"
run_cli dashboard --host server.example --user alice >/dev/null
assert_calls "dashboard:--host server.example --user alice" \
    "dashboard forwards guidance options"

: >"$CALLS"
run_cli doctor >/dev/null
assert_calls "doctor:0:" "doctor delegates to the diagnostic script"

: >"$CALLS"
run_cli install >/dev/null
assert_calls "install:" "install delegates to the pinned installer"

if run_cli unknown >/dev/null 2>&1; then
    fail "unknown command fails"
fi
pass "unknown command fails"

printf '\n%d CLI tests passed\n' "$passes"
