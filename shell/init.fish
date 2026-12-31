set -g __vesper_status 0
set -g __vesper_elapsed 0
if test "$VESPER_MODE" != shell
    /bin/bash "$VESPER_SHELL_DIR/run.sh"
    set -g __vesper_status $status
    if test "$VESPER_INTEGRATION" = 1
        printf '\033]133;D;%d\007\033]7501;state=clear\007\033]2;Vesper\007' $__vesper_status
    end
end
set -e VESPER_MODE
test "$VESPER_INTEGRATION" = 1; or return 0
set -g __vesper_cwd "$VESPER_CWD"
set -e VESPER_CWD
set -g __vesper_encoded_dir ''
set -g __vesper_project "$PWD"
set -g __vesper_hint_proj ''
set -g __vesper_hint_val ''
set -g __vesper_echo_ready 0
set -g __vesper_echo_writes 0
function __vesper_begin --on-event fish_preexec
    printf '\033]133;C\007'
end
function __vesper_echo_record
    set -l code $argv[1]
    set -l elapsed $argv[2]
    set -l oldpwd $argv[3]
    set -l cmd $argv[4]
    test -n "$cmd"; or return
    string match -qr '^ ' -- "$cmd"; and return
    string match -qr '[\x00-\x1f\x7f]' -- "$cmd"; and return
    test (string length -- "$cmd") -le 2048; or return
    string match -qr '[\x00-\x1f\x7f]' -- "$oldpwd"; and return
    set -l proj "$__vesper_project"
    test -n "$proj"; or set proj "$oldpwd"
    set -l base "$HOME/.local/state/vesper"
    set -l hist "$base/history"
    if test $__vesper_echo_ready -ne 1; or not test -f "$hist"; or test -L "$hist"
        if not test -d "$base"
            mkdir -m700 -p -- "$base" 2>/dev/null; or return
        end
        test -O "$base"; and not test -L "$base"; or return
        if not test -e "$hist"
            sh -c 'umask 077 && : >> "$1"' _ "$hist" 2>/dev/null; or return
        end
        test -f "$hist"; and test -O "$hist"; and not test -L "$hist"; or return
        set -g __vesper_echo_ready 1
    end
    set -l ts (date +%s%6N 2>/dev/null; or date +%s)
    printf '%s-%d\t%s\t%s\t%s\t%s\t%s\n' "$ts" $fish_pid "$code" "$elapsed" "$proj" "$oldpwd" "$cmd" >> "$hist" 2>/dev/null; or return
    if test "$code" = 0; and not test -f "$base/favorites"
        set -g __vesper_hint_proj "$proj"
        set -g __vesper_hint_val "$cmd"
    end
end
function __vesper_end --on-event fish_postexec
    set -g __vesper_status $status
    set -g __vesper_elapsed $CMD_DURATION
    printf '\033]133;D;%d\007\033]7501;state=clear\007\033]2;Vesper\007' $__vesper_status
    if test "$VESPER_HISTORY" = 1
        __vesper_echo_record $__vesper_status $__vesper_elapsed "$__vesper_cwd" "$argv[1]"
    end
end
function __vesper_git
    set -l dir "$PWD"
    set -l gitdir "$GIT_DIR"
    set -l ref
    set -g __vesper_project "$PWD"
    set -g __vesper_git_out ''
    if test -z "$gitdir"
        while true
            set gitdir "$dir/.git"
            if test -d "$gitdir"
                set -g __vesper_project "$dir"
                break
            end
            if test -f "$gitdir"
                set -g __vesper_project "$dir"
                read -l line < "$gitdir"; or return
                string match -q 'gitdir: *' -- "$line"; or return
                set gitdir (string sub -s 9 -- "$line")
                string match -q '/*' -- "$gitdir"; or set gitdir "$dir/$gitdir"
                break
            end
            test "$dir" = /; and return
            set dir (path dirname -- "$dir" | string collect)
        end
    end
    test -f "$gitdir/HEAD"; or return
    read ref < "$gitdir/HEAD"; or return
    if string match -q 'ref: refs/heads/*' -- "$ref"
        set ref (string sub -s 17 -- "$ref")
    else if string match -qr '^[a-fA-F0-9]+$' -- "$ref"
        set ref (string sub -l 7 -- "$ref")
    else
        return
    end
    set -g __vesper_git_out (printf '  %s' (string replace -ar '[^a-zA-Z0-9._/-]' '?' -- "$ref"))
end
function fish_prompt
    if test "$PWD" != "$__vesper_cwd"
        /bin/bash "$VESPER_SHELL_DIR/prompt.sh" cwd </dev/null; and set -g __vesper_cwd "$PWD"
    end
    if test "$PWD" != "$__vesper_encoded_dir"
        set -g __vesper_encoded_dir "$PWD"
        set -g __vesper_uri (string escape --style=url -- "$PWD" | string replace -ar '%2[Ff]' '/')
    end
    __vesper_git
    set -l git_out "$__vesper_git_out"
    if test "$VESPER_HISTORY" = 1; and test "$VESPER_SUGGEST" = 1
        set -l base "$HOME/.local/state/vesper"
        if not test -f "$base/history"; and not test -f "$base/favorites"
            set -g __vesper_hint_proj "$__vesper_project"
            set -g __vesper_hint_val ''
        else if test "$__vesper_project" != "$__vesper_hint_proj"
            set -g __vesper_hint_proj "$__vesper_project"
            set -g __vesper_hint_val (/bin/bash "$VESPER_SHELL_DIR/echo.sh" suggest </dev/null 2>/dev/null)
        end
        if test -n "$__vesper_hint_val"
            printf '\033[2m%s\033[0m\n' "$__vesper_hint_val"
        end
    end
    printf '\033]7;file://localhost%s\007\033]133;A\007' "$__vesper_uri"
    set_color d7385a
    printf '%s' (prompt_pwd)
    set_color brblack
    printf '%s' "$git_out"
    if test $__vesper_elapsed -ge 2000
        printf '  %ds' (math -s0 $__vesper_elapsed / 1000)
    end
    if test $__vesper_status -ne 0
        printf '  !%d' $__vesper_status
    end
    set_color d7385a
    printf ' ❯ '
    set_color normal
    printf '\033]133;B\007'
end
