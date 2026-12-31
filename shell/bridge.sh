#!/bin/bash
# The host supplies separate argv entries: pane, operation, target, input.
set -eu
[[ $# == 4 && $1 =~ ^[0-9]+-[0-9]+$ ]] || exit 2
root=${BASH_SOURCE[0]%/*}
export VESPER_SHELL_DIR=$root
if [[ $2 == pulse.pane ]]; then
    export VESPER_PANE_KEY=$1
    exec "$root/../vesper-bridge" "$2" "$3" "$4"
fi
source "$root/paths.sh"
export GIT_TERMINAL_PROMPT=0
file="/tmp/vesper-$UID/$1.cwd"
if [[ -O $file && ! -L $file && -f $file ]]; then
    IFS= read -r -d '' dir <"$file" || :
    client=${file%.cwd}.client
    if [[ -O $client && ! -L $client && -f $client ]]; then
        pid=$(<"$client")
        if [[ $pid =~ ^[0-9]+$ ]]; then
            active=$(tmux list-clients -f "#{==:#{client_pid},$pid}" -F '#{pane_current_path}' 2>/dev/null) || active=
            [[ $active == /* ]] && dir=$active
        fi
    fi
    [[ $dir == /* && -d $dir ]] && cd -P -- "$dir"
fi
exec "$root/../vesper-bridge" "$2" "$3" "$4"
