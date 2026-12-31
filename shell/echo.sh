#!/bin/bash
# Single-line records only. Commands arrive on a pipe, never in another process's argv.
set -eu
export LC_ALL=C PATH=/usr/bin:/bin
umask 077
base=$HOME/.local/state/vesper
project=$(timeout 0.35 git rev-parse --show-toplevel </dev/null 2>/dev/null) || project=$PWD
case $1 in
record)
    IFS= read -r cmd || exit 0
    [[ -n $cmd && $cmd != ' '* && $cmd != *[[:cntrl:]]* && ${#cmd} -le 2048 ]] || exit 0
    [[ $PWD != *[[:cntrl:]]* && $project != *[[:cntrl:]]* ]] || exit 0
    [[ $2 =~ ^[0-9]+$ && $3 =~ ^[0-9]+$ && ${#PWD} -le 2048 && ${#project} -le 2048 ]] || exit 1
    mkdir -p -- "$base"
    ;;
echo.history|echo.favorites|echo.clear|suggest) [[ -d $base ]] || exit 0 ;;
echo.save|echo.remove) [[ $2 =~ ^[0-9-]+$ ]] || exit 1 ;;
*) exit 2 ;;
esac
[[ -O $base && ! -L $base && $(stat -c %a -- "$base") == 700 ]] || exit 1
cd -- "$base"
for file in history favorites; do
    [[ ! -L $file && ( ! -e $file || ( -f $file && -O $file && $(stat -c %a "$file") == 600 ) ) ]] || exit 1
done
exec 8< .
flock -w 0.5 8
replace() {
    local tmp
    tmp=$(mktemp .echo.XXXXXXXX)
    if "${@:2}" > "$tmp"; then mv -f -- "$tmp" "$1"; else rm -f -- "$tmp"; return 1; fi
}
case $1 in
record)
    printf '%s-%d\t%s\t%s\t%s\t%s\t%s\n' "${EPOCHREALTIME/./}" "$$" "$2" "$3" "$project" "$OLDPWD" "$cmd" >> history
    if (( $(stat -c %s history) > 2097152 )); then replace history tail -256 history; fi
    exit 0 ;;
echo.clear) rm -f -- history ;;
echo.save)
    [[ -f history ]] || exit 1
    if [[ ! -f favorites ]] || ! grep -q "^$2"$'\t' favorites; then
        grep -m1 "^$2"$'\t' history >> favorites
        if (( $(wc -l <favorites) > 256 )); then replace favorites tail -256 favorites; fi
    fi ;;
echo.remove)
    replace favorites awk -F '\t' -v id="$2" '$1!=id' favorites ;;
esac
[[ -f history || -f favorites ]] || exit 0
# Prefer pinned entries and current project, newest first within each group.
{
    if [[ -f favorites ]]; then tac favorites; fi
    printf '%s\n' '---'
    if [[ $1 != echo.favorites && -f history ]]; then tail -1000 history | tac; fi
} | PROJECT="$project" awk -F '\t' -v mode="$1" '
BEGIN {fav=1}
$0=="---" {fav=0; next}
NF==6 && !seen[$5 FS $6]++ {
    local_project=($4==ENVIRON["PROJECT"])
    if(mode=="suggest") {if(local_project && $2==0) { print $6; exit }; next}
    row=sprintf("%d\t%s\t%sExit %s   %s ms\t%s\t%s",fav,$1,local_project?"Project   ":"",$2,$3,$5,$6)
    if(fav || local_project) print row; else other[++n]=row
}
END {for(i=1;i<=n;i++) print other[i]}'
