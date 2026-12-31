#!/usr/bin/env bash
# Usage: bash tests/signals.sh /absolute/path/to/vesper-bridge
set -euo pipefail
[[ $# == 1 && $1 == /* && -x $1 ]] || exit 2
bridge=$1
export VESPER_SHELL_DIR=$(realpath -e -- "$(dirname -- "$0")/../shell")
work=$(mktemp -d /tmp/vesper-signals.XXXXXXXX)
child=
owned() {
    [[ $child =~ ^[1-9][0-9]+$ && -r /proc/$child/stat ]] || return 1
    read -ra fields < "/proc/$child/stat" || return 1
    [[ ${fields[0]} == "$child" && ${fields[1]} == '(VesperProbe)' && ${fields[3]} == "$$" ]]
}
cleanup() {
    if owned; then kill -TERM -- "$child" || :; wait "$child" || :; fi
    rm -rf -- "$work"
}
trap cleanup EXIT
export HOME=$work XDG_CONFIG_HOME=$work/.config GIT_CEILING_DIRECTORIES=/tmp GIT_CONFIG_NOSYSTEM=1
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_CONFIG_GLOBAL VESPER_HISTORY BASH_ENV
cd "$work"
fail() { printf 'signals: %s\n' "$*" >&2; exit 1; }
has() { [[ $out == *"$1"* ]] || fail "missing $1"; }
lacks() { [[ $out != *"$1"* ]] || fail "unexpected $1"; }
call() {
    out=$("$bridge" "$1" "${2-}" "${3-}") || fail "$1 exited $?"
    [[ $out == $'vesper1\t'* ]] || fail "$1: missing header"
    if [[ $1 == "$expected_error" ]]; then has $'\nerror\t'; else lacks $'\nerror\t'; fi
}
expected_error=
reject() { local expected_error=$1; call "$@"; }
record() { printf '%s\n' "$1" | bash "$VESPER_SHELL_DIR/finish.sh" "${2-0}" 42 "$PWD"; }
suggest() { bash "$VESPER_SHELL_DIR/echo.sh" suggest </dev/null; }

base=$HOME/.local/state/vesper
git init -q project
mkdir project/Quarry elsewhere
cd project/Quarry
call echo.history
has 'No matching commands'
record 'disabled'
export VESPER_HISTORY=1
record ' private'
record $'multiple\nlines'
record $'control\tcharacter'
record "$(printf '%02049d' 0)"
[[ ! -e $base ]] || fail 'ignored command created state'
record 'build 100%'
[[ $(stat -c %a "$base" "$base/history") == $'700\n600' ]] || fail 'history permissions'
call echo.history '' Qrr
has $'build 100%25\tProject   Exit 0   42 ms\thost.insert\tbuild 100%25'
id=${out##*$'\techo.save\t'}
[[ $id =~ ^[0-9]+-[0-9]+$ ]] || fail 'missing record ID'
cd ..
[[ $(suggest) == 'build 100%' ]] || fail 'subdirectory outside project'
record 'compile latest'
record 'compile latest'
record 'broken' 7
[[ $(suggest) == 'compile latest' ]] || fail 'suggested failed command'
(cd ../elsewhere; [[ -z $(suggest) ]] || fail 'cross-project suggestion'; record 'remote')
call echo.history
has $'Project   Exit 7   42 ms'
[[ $out == *broken*'compile latest'*build*remote* ]] || fail 'project ordering'
[[ $(grep -c $'^action\tcompile latest\t' <<< "$out") == 1 ]] || fail 'duplicate command'
call echo.history '' cmplt
has 'compile latest'
lacks 'broken'
lacks 'remote'
call echo.history '' ZZZZ
has 'No matching commands'
reject echo.save invalid
call echo.save "$id"
has $'\techo.remove\t'"$id"
call echo.save "$id"
[[ $(stat -c %a "$base/favorites") == 600 && $(wc -l < "$base/favorites") == 1 ]] || fail 'favorite permissions or duplicate'
call echo.favorites
has 'build 100%25'
lacks 'compile latest'
[[ $(suggest) == 'build 100%' ]] || fail 'favorite not preferred'

# Exceed the history size cap without invoking the hook thousands of times.
awk -v p="$PWD" 'BEGIN {for(i=1;i<=1100;i++) printf "%d-1\t0\t1\t%s\t%s\t%02000d\n",i,p,p,i}' >> "$base/history"
record 'after rotation'
[[ $(wc -l < "$base/history") == 256 ]] || fail 'history not trimmed'
call echo.history
has 'after rotation'
has 'build 100%25'
has $'\tconfirm:echo.clear\t'
call echo.clear
has 'build 100%25'
lacks 'after rotation'
[[ ! -e $base/history ]] || fail 'history not cleared'
call echo.remove "$id"
call echo.favorites
has 'No matching commands'
[[ -z $(suggest) ]] || fail 'cleared command still suggested'
record 'new history'
chmod 644 "$base/history"
reject echo.history
lacks 'new history'
rm -- "$base/history"
ln -s favorites "$base/history"
reject echo.history
reject echo.clear
[[ -L $base/history && -f $base/favorites ]] || fail 'clear accepted symlink'
rm -- "$base/history"
call echo.history
has 'No matching commands'

call pulse.overview
has $'meter\tCPU\t'
has $'meter\tMemory '
has $'meter\tDisk '
has $'info\tNetwork\t'
call pulse.processes '' 'impossible-name-longer-than-comm'
has 'No matching processes'
VESPER_SHELL_DIR=$work/missing reject pulse.overview

# Give the child a known comm and a different argv[0]. Never log process rows.
ln -s /bin/sleep "$work/VesperProbe"
(exec -a hidden-signal-argument "$work/VesperProbe" 30) &
child=$!
for ((i=0; i<100; i++)); do owned && break; sleep 0.01; done
owned || fail 'probe failed to start'
token=$child:${fields[21]}:VesperProbe
for query in vesperprobe "$child"; do
    call pulse.processes '' "$query"
    has $'process\t'"$child  VesperProbe"$'\t'
    has $'\tconfirm:pulse.terminate\t'"$token"
    lacks 'hidden-signal-argument'
done
owned || fail 'probe exited before revalidation'
call pulse.terminate "$child:0:VesperProbe"
has $'warning\tProcess changed or exited'
owned || fail 'stale token killed probe'
call pulse.terminate "$token"
has $'success\tSIGTERM sent'
status=0
wait "$child" || status=$?
child=
[[ $status == 143 ]] || fail 'probe did not exit by SIGTERM'
printf 'Echo and Pulse passed\n'
