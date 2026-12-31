#!/usr/bin/env bash
# Usage: bash tests/files.sh /path/to/vesper-bridge
set -euo pipefail
[[ $# == 1 ]] || exit 2
bridge=$(realpath -e -- "$1")
[[ -x $bridge ]]
work=$(mktemp -d /tmp/vesper-files.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
export HOME=$work XDG_CONFIG_HOME=$work/.config GIT_CEILING_DIRECTORIES=/tmp GIT_CONFIG_NOSYSTEM=1
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_CONFIG_GLOBAL
cd "$work"

fail() { printf 'file.%s: %s\n' "$action" "$*" >&2; exit 1; }
has() { [[ $out == *"$1"* ]] || fail "missing $1"; }
lacks() { [[ $out != *"$1"* ]] || fail "unexpected $1"; }
call() {
    action=$1
    out=$("$bridge" "file.$1" "$2" "${3-}") || fail "bridge exited $?"
    has $'vesper1\t'
    if [[ $action == "$expected_error" ]]; then has $'\nerror\t'; else lacks $'\nerror\t'; fi
}
reject() { local expected_error=$1; call "$@"; }
expected_error=''

call mkdir "$work" box
has $'confirm:file.makeDir\t'"$work/box"
[[ ! -e box ]]
call makeDir "$work/box"
[[ -d box ]]
reject create "$work" ../escape
reject delete "$work"
name=$'-café %3A:\tline\nend'
encoded='-café %253A:%09line%0Aend'
call create "$work" "$name"
has $'confirm:file.createNew\t'"$work/$encoded"
[[ ! -e $name ]]
call createNew "$work/$name"
[[ -f $name && ! -s $name ]]
printf 'first line\nsecond line\n' > "$name"
reject createNew "$work/$name"
call list "$work"
has $'dir\tbox\t\tfile.list\t'"$work/box"
has $'file\t'"$encoded"$'\t\tfile.preview\t'"$work/$encoded"
call preview "$work/$name"
has $'code\tfirst line\t'
has $'code\tsecond line\t'

# Consume the actual confirmation payload, decoding the outer TSV escapes once.
transfer() {
    local marker=$'\tconfirm:file.transfer\t' pair
    has "$marker"
    pair=${out#*"$marker"}
    pair=${pair%%$'\n'*}
    pair=${pair//%09/$'\t'}
    pair=${pair//%0A/$'\n'}
    call transfer "${pair//%25/%}"
    has $'success\tMoved\t'
}
reject rename "$work/$name" box
call rename "$work/$name" draft
[[ -f $name && ! -e draft ]]
transfer
[[ ! -e $name && -f draft ]]
call move "$work/draft" 'box/needle:1'
transfer
[[ ! -e draft && $(<box/needle:1) == $'first line\nsecond line' ]]

mkdir .hidden
touch .hidden/needle .needle
ln -s box shortcut
call list "$work"
lacks "$work/.hidden"
lacks .needle
call hidden "$work"
has $'file.previewHidden\t'"$work/.needle"
has $'file.hidden\t'"$work/.hidden"
call find "$work" needle
has $'file.preview\t'"$work/box/needle:1"
lacks shortcut/
lacks .hidden/
lacks .needle
call findHidden "$work" needle
has $'file.previewHidden\t'"$work/.hidden/needle"
call preview shortcut
has 'Links are not followed'
call delete "$work/shortcut"
[[ ! -L shortcut && -f box/needle:1 ]]
call delete "$work/box"
[[ ! -e box ]]

printf 'a\0b' > sample
call preview sample
has $'info\tBinary file\t'
lacks $'\ncode\t'
printf '\211PNG\r\n\032\n' > sample.PNG
call preview sample.PNG
has $'host.image\t'"$work/sample.PNG"
call delete "$work/sample"
[[ ! -e sample ]]

mkdir pages
touch pages/.first pages/{001..401}
call list pages
has $'file.preview\t'"$work/pages/400"
lacks /401
has $'file.page\t1:'"$work/pages"
call page "1:$work/pages"
has $'file.page\t0:'"$work/pages"
has $'file.preview\t'"$work/pages/401"
lacks /400
lacks 'Next page'
call pageHidden "1:$work/pages"
has $'file.pageHidden\t0:'"$work/pages"
has $'file.previewHidden\t'"$work/pages/400"
printf 'Files: OK\n'
