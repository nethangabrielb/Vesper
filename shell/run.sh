#!/bin/bash
set -eu

# Keep stdin attached to the PTY. Only the argument vector travels over fd 9.
mapfile -d '' -t args <&9
exec 9<&-
mode=$VESPER_MODE
if [[ $VESPER_INTEGRATION == 1 ]]; then printf '\033]133;C\007'; fi
unset VESPER_MODE
case $mode in
    editor)
        editor=${VISUAL:-${EDITOR:-editor}}
        if ! type -P -- "$editor" >/dev/null; then editor=vi; fi
        exec -- "$editor" -- "${args[0]}" ;;
    agent)
        # A profile may replace rather than extend its inherited PATH.
        source "$VESPER_SHELL_DIR/paths.sh"
        exec -- "${args[@]}" ;;
    exec) exec -- "${args[@]}" ;;
    persist)
        if [[ $VESPER_INTEGRATION != 1 ]]; then exec tmux new-session -A -s "${args[0]}"; fi
        # Track this attachment, not the session name: a client can switch sessions.
        trap 'rm -f -- "$VESPER_BASE.client"' EXIT
        (
            printf '%s' "$BASHPID" >"$VESPER_BASE.client"
            exec tmux new-session -A -s "${args[0]}"
        ) ;;
    *) exit 2 ;;
esac
