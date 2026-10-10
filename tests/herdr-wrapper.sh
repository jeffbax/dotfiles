#!/bin/sh
set -eu

repo_dir="$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"
wrapper="$repo_dir/dot_config/fish/chezmoi/common/herdr.fish"
# Keep the fixture socket address below macOS's Unix socket path limit.
test_dir="$(mktemp -d /tmp/herdr-test.XXXXXX)"
trap 'rm -rf "$test_dir"' 0 HUP INT TERM
mkdir -p "$test_dir/bin" "$test_dir/home/Library/Group Containers/2BUA8C4S2C.com.1password/t"
agent_socket="$test_dir/home/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
if python3 -c 'import socket, sys; agent = socket.socket(socket.AF_UNIX); agent.bind(sys.argv[1]); agent.close()' "$agent_socket" 2>/dev/null; then
  :
elif [ -S "${SSH_AUTH_SOCK:-}" ]; then
  # Restricted runners may inspect existing sockets but cannot create them.
  ln -s "$SSH_AUTH_SOCK" "$agent_socket"
else
  printf '%s\n' 'A fixture socket or an existing SSH agent socket is required.' >&2
  exit 1
fi

cat >"$test_dir/bin/uname" <<'EOF'
#!/bin/sh
printf '%s\n' "${MOCK_OS:-Darwin}"
EOF
cat >"$test_dir/bin/herdr" <<'EOF'
#!/bin/sh
printf '%s\n' "${SSH_AUTH_SOCK-unset}" "$@"
exit 7
EOF
chmod +x "$test_dir/bin/uname" "$test_dir/bin/herdr"

check() {
  expected="$1"
  shift
  # shellcheck disable=SC2016
  output="$(env -u SSH_AUTH_SOCK -u SSH_CONNECTION -u SSH_TTY HOME="$test_dir/home" PATH="$test_dir/bin:$PATH" "$@" fish --no-config -c '
    source $argv[1]
    set -l before "$SSH_AUTH_SOCK"
    herdr server "argument with spaces"
    set -l result $status
    test "$SSH_AUTH_SOCK" = "$before"; or exit 1
    test $result -eq 7; or exit 1
  ' "$wrapper")"
  [ "$output" = "$(printf '%s\n' "$expected" server 'argument with spaces')" ] || {
    printf 'Unexpected wrapper output: %s\n' "$output" >&2
    exit 1
  }
}

fish --no-execute "$wrapper"
check "$agent_socket"
check "$agent_socket" SSH_AUTH_SOCK=
check "$agent_socket" SSH_AUTH_SOCK=/private/tmp/com.apple.launchd.example/Listeners
check "$agent_socket" SSH_AUTH_SOCK=/tmp/com.apple.launchd.example/Listeners
check /custom/agent.sock SSH_AUTH_SOCK=/custom/agent.sock
check /custom/herdr.sock.agent SSH_AUTH_SOCK=/custom/herdr.sock.agent
check /private/tmp/com.apple.launchd.example/Listeners SSH_AUTH_SOCK=/private/tmp/com.apple.launchd.example/Listeners SSH_CONNECTION='client 1 server 2'
check unset SSH_TTY=/dev/ttys001
check unset MOCK_OS=Linux
rm "$agent_socket"
check unset
: >"$agent_socket"
check unset

printf '%s\n' 'Herdr wrapper checks passed.'
