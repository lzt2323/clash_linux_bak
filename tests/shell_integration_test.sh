#!/usr/bin/env bash
set -u

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
failures=0
test_dir=$(mktemp -d "${TMPDIR:-/tmp}/clash-shell-test.XXXXXX") || exit 1
trap 'rm -rf "$test_dir"' EXIT
project_dir="$test_dir/project with spaces and 'quote"
home_dir="$test_dir/home"
calls_file="$test_dir/calls"
mkdir -p "$project_dir/scripts" "$home_dir"
cp -- "$ROOT_DIR/scripts/shell_integration.sh" "$project_dir/scripts/"
chmod 0755 "$project_dir/scripts/shell_integration.sh"

pass() { printf 'ok - %s\n' "$1"; }
fail() { printf 'not ok - %s\n' "$1" >&2; failures=$((failures + 1)); }

assert_equal() {
	local actual=$1 expected=$2 message=$3
	if [[ "$actual" == "$expected" ]]; then pass "$message"; else
		fail "$message (expected '$expected', got '$actual')"
	fi
}

cat >"$project_dir/clash" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$CLASH_TEST_CALLS"
case "${1:-}" in
	env)
		cat <<'VARS'
export http_proxy=http://127.0.0.1:17890
export https_proxy=http://127.0.0.1:17890
export HTTP_PROXY=http://127.0.0.1:17890
export HTTPS_PROXY=http://127.0.0.1:17890
export all_proxy=socks5h://127.0.0.1:17890
export ALL_PROXY=socks5h://127.0.0.1:17890
export no_proxy=127.0.0.1,localhost
export NO_PROXY=127.0.0.1,localhost
VARS
		;;
	stop) exit "${CLASH_TEST_STOP_STATUS:-0}" ;;
esac
EOF
chmod 0755 "$project_dir/clash"

export CLASH_TEST_CALLS="$calls_file"
integration="$project_dir/scripts/shell_integration.sh"
eval "$("$integration" print)"

clash on >/dev/null
assert_equal "${http_proxy:-}" 'http://127.0.0.1:17890' \
	'clash on changes the current shell'
assert_equal "${ALL_PROXY:-}" 'socks5h://127.0.0.1:17890' \
	'clash on sets uppercase proxy variables'

export ftp_proxy=old socks_proxy=old rsync_proxy=old
clash off >/dev/null
if [[ -z ${http_proxy+x} && -z ${ALL_PROXY+x} && -z ${ftp_proxy+x} &&
	-z ${socks_proxy+x} && -z ${rsync_proxy+x} ]]; then
	pass 'clash off clears all conventional proxy variables'
else
	fail 'clash off clears all conventional proxy variables'
fi

clash status 'argument with spaces' >/dev/null
if grep -Fxq 'status argument with spaces' "$calls_file"; then
	pass 'other commands transparently reach CLI at a path containing spaces'
else
	fail 'other commands transparently reach CLI at a path containing spaces'
fi

eval "$("$integration" print)"
clash on >/dev/null
CLASH_TEST_STOP_STATUS=0 clash stop >/dev/null
stop_status=$?
assert_equal "$stop_status" 0 'clash stop returns success from CLI'
[[ -z ${http_proxy+x} ]] && pass 'successful stop clears current shell proxy' ||
	fail 'successful stop clears current shell proxy'

clash on >/dev/null
CLASH_TEST_STOP_STATUS=7 clash stop >/dev/null 2>"$test_dir/stop-error"
stop_status=$?
assert_equal "$stop_status" 7 'failed stop preserves CLI exit status'
[[ -z ${http_proxy+x} ]] && pass 'failed stop still clears current shell proxy' ||
	fail 'failed stop still clears current shell proxy'
if grep -Fq '已清除当前终端代理变量' "$test_dir/stop-error"; then
	pass 'failed stop explains cleanup semantics'
else
	fail 'failed stop explains cleanup semantics'
fi

HOME="$home_dir" SHELL=/bin/bash "$integration" install >/dev/null
HOME="$home_dir" SHELL=/bin/bash "$integration" install >/dev/null
marker_count=$(grep -Fc '# >>> clash_linux shell integration >>>' "$home_dir/.bashrc")
assert_equal "$marker_count" 1 'bash install is idempotent'
if grep -Fq 'project with spaces' "$home_dir/.bashrc" &&
	grep -Fq 'shell_integration.sh' "$home_dir/.bashrc"; then
	pass 'installed loader safely quotes a complex project path'
else
	fail 'installed loader safely quotes a complex project path'
fi

shim_path="$home_dir/.local/bin/clash"
if [[ -x "$shim_path" ]]; then
	pass 'shell-init installs a clash command shim'
else
	fail 'shell-init installs a clash command shim'
fi

other_dir="$test_dir/other-project"
mkdir -p "$other_dir"
: >"$calls_file"
HOME="$home_dir" PATH="$home_dir/.local/bin:$PATH" CLASH_TEST_CALLS="$calls_file" \
	bash -c 'cd "$1" && clash status "from elsewhere"' _ "$other_dir" >/dev/null
if grep -Fxq 'status from elsewhere' "$calls_file"; then
	pass 'installed clash command works outside the project directory'
else
	fail 'installed clash command works outside the project directory'
fi

HOME="$home_dir" SHELL=/bin/bash bash -c \
	'source "$HOME/.bashrc"; type clash >/dev/null; clash on >/dev/null; [[ "$http_proxy" == http://127.0.0.1:17890 ]]'
[[ $? -eq 0 ]] && pass 'installed bash loader activates wrapper' ||
	fail 'installed bash loader activates wrapper'

HOME="$home_dir" SHELL=/bin/zsh "$integration" install --shell zsh >/dev/null
[[ -s "$home_dir/.zshrc" ]] && pass 'explicit zsh install writes user zsh rc' ||
	fail 'explicit zsh install writes user zsh rc'

HOME="$home_dir" SHELL=/bin/bash "$integration" uninstall >/dev/null
if grep -Fq '# >>> clash_linux shell integration >>>' "$home_dir/.bashrc"; then
	fail 'uninstall removes managed loader'
else
	pass 'uninstall removes managed loader'
fi

printf '\nShell integration: %d failed\n' "$failures"
[[ $failures -eq 0 ]]
