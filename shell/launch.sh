#!/bin/bash
# Positional protocol shared with the ConPTY launcher. No shell evaluation of user argv.
set -eu
(( $# >= 6 )) || exit 2
profile=$1 integration=$2 history_on=$3 suggest=$4 pane=$5 mode=$6
shift 6
dir=${BASH_SOURCE[0]%/*}
[[ $dir == /* && $pane =~ ^[a-zA-Z0-9_.-]{1,128}$ ]] || exit 2
case $profile in
    auto) bin=${SHELL:-bash}; profile=${bin##*/}
          case $profile in bash|fish|zsh) ;; *) profile=bash; bin=bash ;; esac ;;
    bash|fish|zsh) bin=$profile ;;
    /bin/bash|/bin/zsh|/bin/fish|/usr/bin/bash|/usr/bin/zsh|/usr/bin/fish) bin=$profile; profile=${bin##*/} ;;
    *) exit 2 ;;
esac
if [[ $bin != /* ]]; then bin=$(type -P "$profile") || bin=; fi
[[ -f $bin && -x $bin ]] || { printf 'Vesper: %s is not installed.\n' "$profile" >&2; exit 127; }
case $mode in
    shell) ;;
    agent|exec) (( $# )) || exit 2 ;;
    editor) (( $# == 1 )) || exit 2 ;;
    persist) (( $# == 1 )) && [[ $1 =~ ^[a-zA-Z0-9_-]{1,96}$ ]] || exit 2 ;;
    *) exit 2 ;;
esac
export TERM_PROGRAM=Vesper VESPER_INTEGRATION=$integration
# The launcher holds the controlling terminal for the shell's lifetime. Record
# its kernel identity, not the initial foreground group (job control changes it).
runtime=/tmp/vesper-$UID
base=$runtime/$pane
if { mkdir -m700 -- "$runtime" 2>/dev/null || [[ -d $runtime ]]; } &&
   [[ -O $runtime && ! -L $runtime && $(stat -c %a -- "$runtime") == 700 ]]; then
    stat=$(<"/proc/$$/stat")
    read -ra fields <<< "${stat##*) }"
    marker="$$ ${fields[19]} ${fields[3]} ${fields[4]}"
    publish_marker() {
        local tmp
        tmp=$(mktemp -- "$base.pty.XXXXXXXX") || return 1
        if printf '%s\n' "$marker" > "$tmp" && mv -fT -- "$tmp" "$base.pty"; then return 0; fi
        rm -f -- "$tmp"
        return 1
    }
    cleanup() {
        [[ -f $base.pty && ! -L $base.pty && $(<"$base.pty") == "$marker" ]] || return 0
        rm -f -- "$base.pty"
        if [[ $integration == 1 ]]; then rm -f -- "$base.cwd" "$base.client"; fi
    }
    if publish_marker; then
        if [[ ${VESPER_PTY_CLEANUP-} != 1 || $mode != shell ]]; then
            trap cleanup EXIT
        fi
    elif [[ $integration == 1 && ( ${VESPER_PTY_CLEANUP-} != 1 || $mode != shell ) ]]; then
        trap 'rm -f -- "$base.cwd" "$base.client"' EXIT
    fi
elif [[ $integration == 1 ]]; then
    exit 1
fi
source "$dir/paths.sh"
if [[ $integration == 0 && $mode == shell ]]; then
    if [[ ${VESPER_PTY_CLEANUP-} == 1 ]]; then exec "$bin" -i; fi
    "$bin" -i; exit
fi
export VESPER_SHELL_DIR=$dir VESPER_MODE=$mode
if [[ $mode != shell ]]; then
    # A separate inherited descriptor, not a here-document on the terminal's stdin.
    exec 9< <(printf '%s\0' "$@")
fi
if [[ $integration == 1 ]]; then
    export VESPER_BASE=$base VESPER_HISTORY=$history_on VESPER_SUGGEST=$suggest
    _t=$(/usr/bin/mktemp -- "$base.XXXXXXXX") && { printf '%s' "$PWD" >"$_t" && /bin/mv -fT -- "$_t" "$base.cwd" || /bin/rm -f -- "$_t"; }
    export VESPER_CWD=$PWD
fi
if [[ ${VESPER_PTY_CLEANUP-} == 1 && $mode == shell ]]; then
    case $profile in
        bash) exec "$bin" --rcfile "$dir/bashrc" -i ;;
        fish) exec "$bin" -i -C 'source "$VESPER_SHELL_DIR/init.fish"' ;;
        zsh) VESPER_ZDOTDIR=${ZDOTDIR-$HOME} ZDOTDIR=$dir/zsh exec "$bin" -i ;;
    esac
fi
case $profile in
    bash) "$bin" --rcfile "$dir/bashrc" -i ;;
    fish) "$bin" -i -C 'source "$VESPER_SHELL_DIR/init.fish"' ;;
    zsh) VESPER_ZDOTDIR=${ZDOTDIR-$HOME} ZDOTDIR=$dir/zsh "$bin" -i ;;
esac
