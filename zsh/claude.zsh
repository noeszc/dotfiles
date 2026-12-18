ca() {
    local root="$HOME/.claude-accounts" shared="$HOME/.claude"
    local -a names=("$root"/*(N:t))
    if [[ $# -eq 0 ]]; then
        print -l $names
        return 0
    fi

    local config_dir="$root/$1"
    if [[ ! "$1" =~ '^[a-zA-Z0-9][a-zA-Z0-9_-]*$' || ! -d "$config_dir" ]]; then
        printf 'No such account: %s\nAccounts: %s\nNew one: mkdir -m 700 %s/<name>\n' \
            "$1" "${(j:, :)names}" "$root" >&2
        return 2
    fi
    shift

    # the default account runs untouched
    if [[ "${config_dir:A}" == "${shared:A}" ]]; then
        command claude "$@"
        return
    fi

    # mirror shared skills, drop dead links
    command mkdir -p "$config_dir/skills" || return
    command rm -f "$config_dir"/skills/*(N-@)
    local skill
    for skill in "$shared"/skills/*(N); do
        [[ "${skill:t}" == synced ]] && continue
        command ln -sfn "$skill" "$config_dir/skills/${skill:t}"
    done

    CLAUDE_CONFIG_DIR="$config_dir" command claude "$@"
}
alias pair="$HOME/.config/tmux/agent-pair"
alias pr-review="$HOME/.claude/skills/pr-review/pr-review.sh"

# review a PR in a session that starts on sonnet
review-pr() { claude --model sonnet --strict-mcp-config "/pr-review $*"; }
