#!/bin/bash
# Bash and Zsh source these helpers; Fish and launch.sh only need the atomic writer.
_vesper_publish() {
    local t
    t=$(/usr/bin/mktemp -- "$VESPER_BASE.XXXXXXXX") || return 1
    if printf '%s' "$PWD" >"$t" && /bin/mv -fT -- "$t" "$VESPER_BASE.cwd"; then return; fi
    /bin/rm -f -- "$t"
    return 1
}
if [[ ${1-} == cwd ]]; then
    _vesper_publish </dev/null
    exit $?
fi

if [[ $VESPER_MODE != shell ]]; then
    _vesper_exit=0
    /bin/bash "$VESPER_SHELL_DIR/run.sh" || _vesper_exit=$?
    exec 9<&-
    if [[ $VESPER_INTEGRATION == 1 ]]; then
        printf '\033]133;D;%d\007\033]7501;state=clear\007\033]2;Vesper\007' "$_vesper_exit"
    fi
fi
unset VESPER_MODE

_vesper_directory() {
    local LC_ALL=C c hex i
    [[ $PWD == "$_vesper_cwd" ]] || { _vesper_publish && _vesper_cwd=$PWD; }
    [[ $PWD != "$_vesper_encoded_dir" ]] || return 0
    _vesper_encoded_dir=$PWD
    _vesper_uri=
    for ((i=0; i<${#PWD}; i++)); do
        c=${PWD:$i:1}
        case $c in
            [a-zA-Z0-9/._~-]) _vesper_uri+=$c ;;
            *) printf -v hex '%%%02X' "'$c"; _vesper_uri+=$hex ;;
        esac
    done
}

# Read only Git's small metadata files, never run repository code on a prompt.
# Also records `_vesper_project` (matching `git rev-parse --show-toplevel`, or `$PWD`)
# with zero subprocesses so Echo record/suggest never forks `git`.
_vesper_git() {
    local LC_ALL=C dir=$PWD gitdir=${GIT_DIR-} ref
    _vesper_ref=
    _vesper_project=$PWD
    if [[ -z $gitdir ]]; then
        while :; do
            gitdir=$dir/.git
            if [[ -d $gitdir ]]; then
                _vesper_project=$dir
                break
            fi
            if [[ -f $gitdir ]]; then
                _vesper_project=$dir
                IFS= read -r ref <"$gitdir" || return 0
                [[ $ref == 'gitdir: '* ]] || return 0
                gitdir=${ref#gitdir: }
                [[ $gitdir == /* ]] || gitdir=$dir/$gitdir
                break
            fi
            [[ -n $dir && $dir != / ]] || return 0
            dir=${dir%/*}
        done
    fi
    [[ -f $gitdir/HEAD ]] || return 0
    IFS= read -r ref <"$gitdir/HEAD" || return 0
    case $ref in
        'ref: refs/heads/'*) ref=${ref#ref: refs/heads/} ;;
        ''|*[!a-fA-F0-9]*) return 0 ;;
        *) ref=${ref:0:7} ;;
    esac
    _vesper_ref="  ${ref//[^a-zA-Z0-9._\/-]/?}"
}

_vesper_echo_init() {
    [[ ${_vesper_echo_ready-} == 1 ]] && return 0
    _vesper_echo_base=$HOME/.local/state/vesper
    _vesper_echo_hist=$_vesper_echo_base/history
    _vesper_echo_writes=0
    _vesper_hint_proj=
    _vesper_hint_val=
    if [[ ! -d $_vesper_echo_base ]]; then
        ( umask 077 && mkdir -m700 -p -- "$_vesper_echo_base" ) 2>/dev/null || return 1
    fi
    [[ -O $_vesper_echo_base && ! -L $_vesper_echo_base ]] || return 1
    if [[ ! -e $_vesper_echo_hist ]]; then
        ( umask 077 && : >> "$_vesper_echo_hist" ) 2>/dev/null || return 1
    fi
    [[ -f $_vesper_echo_hist && -O $_vesper_echo_hist && ! -L $_vesper_echo_hist ]] || return 1
    _vesper_echo_ready=1
    return 0
}

# Zero-subprocess privacy-preserving command recorder (exact byte-compatible format with echo.sh).
_vesper_echo_record() {
    local code=$1 elapsed=$2 oldpwd=$3 cmd=$4 proj ts
    [[ ${VESPER_HISTORY-} == 1 ]] || return 0
    [[ -n $cmd && $cmd != ' '* && $cmd != *$'\n'* && $cmd != *[[:cntrl:]]* && ${#cmd} -le 2048 ]] || return 0
    [[ $oldpwd != *[[:cntrl:]]* && ${#oldpwd} -le 2048 ]] || return 0
    [[ $code =~ ^[0-9]+$ && $elapsed =~ ^[0-9]+$ ]] || return 0
    _vesper_echo_init || return 0
    proj=${_vesper_project:-$oldpwd}
    [[ $proj != *[[:cntrl:]]* && ${#proj} -le 2048 ]] || return 0
    if [[ ! -f $_vesper_echo_hist || -L $_vesper_echo_hist ]]; then
        _vesper_echo_ready=0
        _vesper_echo_init || return 0
    fi
    ts=${EPOCHREALTIME/[.,]/}
    printf '%s-%d\t%s\t%s\t%s\t%s\t%s\n' "$ts" "$$" "$code" "$elapsed" "$proj" "$oldpwd" "$cmd" >> "$_vesper_echo_hist" 2>/dev/null || return 0
    if (( code == 0 )) && [[ ! -f $_vesper_echo_base/favorites ]]; then
        _vesper_hint_proj=$proj
        _vesper_hint_val=$cmd
    fi
    _vesper_echo_writes=$(( _vesper_echo_writes + 1 ))
    if (( _vesper_echo_writes >= 256 )); then
        _vesper_echo_writes=0
        if [[ -f $_vesper_echo_hist ]] && (( $(/usr/bin/stat -c %s -- "$_vesper_echo_hist" 2>/dev/null || printf 0) > 2097152 )); then
            (
                umask 077
                cd -- "$_vesper_echo_base" 2>/dev/null || exit 0
                exec 8< .
                /usr/bin/flock -w 0.5 8 || exit 0
                tmp=$(/usr/bin/mktemp .echo.XXXXXXXX) || exit 0
                if /usr/bin/tail -256 history > "$tmp" && /bin/mv -f -- "$tmp" history; then :; else /bin/rm -f -- "$tmp"; fi
            ) </dev/null >/dev/null 2>&1 || :
        fi
    fi
}

_vesper_echo_suggest() {
    local proj=${_vesper_project:-$PWD}
    if [[ ! -f ${_vesper_echo_hist:-$HOME/.local/state/vesper/history} && ! -f $HOME/.local/state/vesper/favorites ]]; then
        _vesper_hint_proj=$proj
        _vesper_hint_val=
        return 0
    fi
    if [[ $proj != "${_vesper_hint_proj-}" ]]; then
        _vesper_hint_proj=$proj
        _vesper_hint_val=$(/bin/bash "$VESPER_SHELL_DIR/echo.sh" suggest </dev/null 2>/dev/null || :)
    fi
    [[ -z ${_vesper_hint_val-} ]] || printf '\033[2m%s\033[0m\n' "$_vesper_hint_val"
}

_vesper_render() {
    local code=$1 elapsed=$2
    _vesper_info=
    if (( elapsed >= 0 )); then
        printf '\033]133;D;%d\007\033]7501;state=clear\007\033]2;Vesper\007' "$code"
        if (( elapsed >= 2000 )); then
            _vesper_info="  $((elapsed/1000))s"
        fi
        if (( code )); then _vesper_info+="  !$code"; fi
    fi
    if [[ -n ${_vesper_exit-} ]]; then
        if (( _vesper_exit )); then _vesper_info="  !$_vesper_exit"; fi
        unset _vesper_exit
    fi
    _vesper_directory
    # DrvFS metadata access alone can cost several milliseconds. Refresh on the
    # first prompt each second, or immediately when the repository path changes.
    if [[ $PWD != /mnt/* || $PWD != "${_vesper_git_pwd-}" || $SECONDS != "${_vesper_git_second-}" || "${GIT_DIR-}" != "${_vesper_git_dir-}" ]]; then
        _vesper_git_pwd=$PWD _vesper_git_second=$SECONDS _vesper_git_dir=${GIT_DIR-}
        _vesper_git
    fi
    if [[ ${VESPER_HISTORY-} == 1 && ${VESPER_SUGGEST-} == 1 ]]; then
        _vesper_echo_suggest
    fi
    printf '\033]7;file://localhost%s\007\033]133;A\007' "$_vesper_uri"
}
