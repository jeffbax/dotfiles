function herdr --wraps=herdr --description 'Launch Herdr with the 1Password SSH agent on macOS'
    set -l agent_socket "$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"

    if test (uname -s) = Darwin; and test -S "$agent_socket"; and not set -q SSH_CONNECTION; and not set -q SSH_TTY
        # Preserve forwarded/custom agents; only replace the default macOS agent.
        switch "$SSH_AUTH_SOCK"
            case '' '/private/tmp/com.apple.launchd.*/Listeners' '/tmp/com.apple.launchd.*/Listeners'
                command env SSH_AUTH_SOCK="$agent_socket" herdr $argv
                return $status
        end
    end

    command herdr $argv
end
