#!/usr/bin/env bash
# Usage: bash tests/workload.sh /absolute/path/to/vesper-bridge
set -euo pipefail
[[ $# == 1 && $1 == /* && -x $1 ]] || exit 2
root=$(cd -- "${BASH_SOURCE[0]%/*}/.." && pwd)
work=$(mktemp -d /tmp/vesper-workload.XXXXXXXX)
export PATH=/usr/bin:/bin HOME=$work
unset BASH_ENV
cd "$work"
mkdir shell
cp "$root/shell/"{launch.sh,paths.sh,bridge.sh,pulse.sh,bashrc,prompt.sh,run.sh} shell/
ln -s -- "$1" vesper-bridge
ln -s /bin/sleep VesperBack
ln -s /bin/sleep VesperSleep
mkfifo input ready
exec 7<>input 8<>ready
key=$$-$RANDOM$RANDOM
marker=/tmp/vesper-$UID/$key.pty
[[ ! -e $marker && ! -L $marker ]] || exit 1
cleanup() {
    if [[ -n ${child:-} ]]; then
        printf '\003exit 0\n' >&7
        wait "$child" || :
    fi
    rm -f -- "$marker"
    rm -rf -- "$work"
}
trap cleanup EXIT
cat >VesperHot <<'AGENT'
#!/bin/bash
[[ $1 == private-argument && -t 0 ]] || exit 1
./VesperSleep 10 &
sleeper=$!
trap 'kill "$sleeper" 2>/dev/null || :; wait "$sleeper" || :' EXIT
printf 'busy\n' >ready
while :; do :; done
AGENT
chmod +x VesperHot
fail() { printf 'workload: %s\n' "$*" >&2; exit 1; }
call() {
    out=$(env -i PATH="$PATH" HOME="$work" /bin/bash "$work/shell/bridge.sh" "$1" "$2" "$key" "$key")
    [[ $out == $'vesper1\t'* && $out != *$'\nerror\t'* ]] || fail "bridge: $2"
}
call "$key" pulse.overview
[[ $out == *$'action\tThis pane\t'*$'\tpulse.pane\t'* ]] || fail 'overview action'
for integration in 1 0; do
    if (( integration )); then mode='agent ./VesperHot private-argument'; else mode=shell; fi
    env -i HOME="$work" PATH="$PATH" SHELL=/bin/bash TERM=xterm HISTFILE=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_CEILING_DIRECTORIES=/tmp \
        timeout 10 script -qefc "exec /bin/bash '$work/shell/launch.sh' bash $integration 0 0 $key $mode" /dev/null <&7 >terminal &
    child=$!
    if (( !integration )); then printf './VesperBack 10 & back=$!; ./VesperHot private-argument\n' >&7; fi
    read -rt 4 state <&8 && [[ $state == busy ]] || fail 'foreground job did not start'
    call "$key" pulse.pane
    [[ $out == *VesperHot* && $out == *VesperSleep* && $out != *VesperBack* && $out != *private-argument* ]] || fail 'foreground isolation'
    grep -Eq 'CPU .*	[1-9][0-9]*[.]' <<< "$out" || fail 'live CPU'
    grep -Eq 'Resident memory .*	[1-9][0-9]*[.][0-9] MiB' <<< "$out" || fail 'RSS'
    call "0-$$" pulse.pane
    [[ $out == *'Pane unavailable'* ]] || fail 'accepted key from action arguments'
    read -r pid born sid device < "$marker"
    printf '%s 0 %s %s\n' "$pid" "$sid" "$device" > "$marker"
    call "$key" pulse.pane
    [[ $out == *'Pane unavailable'* && $out != *VesperHot* ]] || fail 'stale identity accepted'
    printf '%s %s %s %s\n' "$pid" "$born" "$sid" "$device" > "$marker"
    printf '\003' >&7
    printf 'printf "done\\n" >ready\n' >&7
    read -rt 4 state <&8 && [[ $state == done ]] || fail 'interrupt did not return shell'
    call "$key" pulse.pane
    [[ $out == *bash* && $out != *VesperHot* ]] || fail 'foreground change'
    if (( !integration )); then printf 'kill "$back"; wait "$back"\n' >&7; fi
    printf 'exit 0\n' >&7
    wait "$child"
    child=
    [[ ! -e $marker ]] || fail 'launcher marker left behind'
    call "$key" pulse.pane
    [[ $out == *'Pane unavailable'* ]] || fail 'closed pane'
done
printf 'PASS: foreground CPU, RSS, privacy, stale markers, Ctrl-C and exit with and without integration\n'
