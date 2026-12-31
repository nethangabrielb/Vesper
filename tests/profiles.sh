#!/usr/bin/env bash
# Usage: bash tests/profiles.sh [extracted Ubuntu package root]
set -euo pipefail
launcher=$(realpath -e -- "$(dirname -- "$0")/../shell/launch.sh")
work=$(mktemp -d /tmp/vesper-profiles.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
paths=(PATH=/usr/bin:/bin)
if [[ $# == 1 ]]; then
    aux=$(realpath -e -- "$1")
    lib=$aux/usr/lib/x86_64-linux-gnu
    paths=(PATH="$aux/bin:$aux/usr/bin:/usr/bin:/bin" LD_LIBRARY_PATH="$lib"
        TEST_MODULE_PATH="$lib/zsh/5.9" FPATH="$aux/usr/share/zsh/functions/Misc"
        fish_function_path="$aux/usr/share/fish/functions")
fi
fail() { printf 'profiles: %s history=%s: %s\n' "$profile" "$history" "$1" >&2; exit 1; }
# Consume output in order: terminal echo of a typed command is not its result.
expect() {
    [[ $out == *"$1"* ]] || fail "missing $(printf %q "$1")"
    out=${out#*"$1"}
}
complete_command() { expect $'\033]133;D;'"$1"$'\007\033]7501;state=clear\007\033]2;Vesper\007'; }
prompt() {
    expect $'\033]7;file://localhost'"$1"$'\007\033]133;A\007'
    expect '  topic/pty-test'
    expect $'\033]133;B\007'
}
begin=$'\033]133;C\007'
literal='a b; $(echo injected) * "$HOME"'
for profile in zsh fish; do
    for history in 0 1; do
        home=$work/$profile-$history
        mkdir -p "$home/.git" "$home/dir #1"
        cd "$home"
        printf 'ref: refs/heads/topic/pty-test\n' >.git/HEAD
        printf '[[ -z $TEST_MODULE_PATH ]] || module_path=("$TEST_MODULE_PATH" $module_path)\n' >.zshenv
        cmd='exec /bin/bash "$launcher" "$profile" 1 "$history" 0 "$pane"'
        if (( history )); then
            cmd+=' shell'
        else
            cmd+=' exec /usr/bin/printf "<%s>" "$literal" "" -n'
        fi
        out=$(env -i "${paths[@]}" HOME="$home" LANG=C.UTF-8 TERM=xterm-256color \
            launcher="$launcher" profile="$profile" history="$history" pane="${work##*/}-$profile-$history" literal="$literal" \
            timeout 8 script -qec "$cmd" /dev/null <<'INPUT'
false
cd 'dir #1'
cat "$VESPER_BASE.cwd"
exit 0
INPUT
        ) || fail "PTY exited $?"
        if (( ! history )); then
            expect "$begin<$literal><><-n>"
            complete_command 0
        fi
        prompt "$home"
        expect "$begin"
        complete_command 1
        prompt "$home"
        expect "$begin"
        complete_command 0
        prompt "$home/dir%20%231"
        expect "$begin"
        expect "$home/dir #1"
        complete_command 0
        log=$home/.local/state/vesper/history
        if (( history )); then
            awk -F '\t' -v home="$home" '
                $2 == 1 && $5 == home && $6 == "false" { failed++ }
                $2 == 0 && $5 == home "/dir #1" && $6 == "cat \"$VESPER_BASE.cwd\"" { changed++ }
                END { exit !(failed == 1 && changed == 1) }
            ' "$log" || fail 'incorrect command history'
        else
            [[ ! -e $log ]] || fail 'recorded history while disabled'
        fi
        printf '%s history=%s: passed\n' "$profile" "$history"
    done
done
