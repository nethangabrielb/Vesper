ZDOTDIR=$VESPER_ZDOTDIR
unset VESPER_ZDOTDIR
[[ ! -f $ZDOTDIR/.zshrc ]] || source "$ZDOTDIR/.zshrc"
source "$VESPER_SHELL_DIR/prompt.sh" hooks
[[ $VESPER_INTEGRATION == 1 ]] || return 0
autoload -Uz add-zsh-hook
zmodload zsh/datetime
typeset -g _vesper_start='' _vesper_cmd='' _vesper_cwd=$VESPER_CWD _vesper_encoded_dir=''
unset VESPER_CWD
_vesper_preexec() {
    _vesper_start=$EPOCHREALTIME
    [[ ${VESPER_HISTORY-} != 1 ]] || _vesper_cmd=$1
    printf '\033]133;C\007'
}
_vesper_precmd() {
    local code=$?
    local -i elapsed=-1
    if [[ -n $_vesper_start ]]; then
        elapsed=$(( (EPOCHREALTIME - _vesper_start) * 1000 ))
        (( elapsed >= 0 )) || elapsed=0
        _vesper_start=''
        if [[ ${VESPER_HISTORY-} == 1 && -n $_vesper_cmd ]]; then
            _vesper_echo_record "$code" "$elapsed" "$_vesper_cwd" "$_vesper_cmd"
        fi
        _vesper_cmd=''
    fi
    _vesper_render "$code" "$elapsed"
    PROMPT='%F{197}%1~%f%F{8}'"$_vesper_ref$_vesper_info"'%f %F{197}❯%f %{'$'\033]133;B\007''%}'
}
add-zsh-hook preexec _vesper_preexec
add-zsh-hook precmd _vesper_precmd
