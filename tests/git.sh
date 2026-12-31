#!/usr/bin/env bash
set -euo pipefail
bridge=$(realpath -- "${1:?usage: git.sh /path/to/vesper-bridge}")
for var in ${!GIT_@}; do unset "$var"; done
HOME=$(mktemp -d /tmp/vesper-git.XXXXXXXX)
export HOME
trap 'rm -rf -- "$HOME"' EXIT
export XDG_CONFIG_HOME=$HOME/config GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
export GIT_CEILING_DIRECTORIES=$HOME LC_ALL=C
cd "$HOME"
git config --global user.name Fixture
git config --global user.email fixture@example.invalid

# Match TSV fields, preserving spaces in porcelain status codes.
has() {
    [[ $rows == *"$1"* ]] || {
        printf 'git.%s: missing %q in:\n%s\n' "$action" "$1" "$rows" >&2
        exit 1
    }
}
request() {
    action=$1
    rows=$("$bridge" "git.$1" "${2-}" "${3-}")
    has $'vesper1\t'
}
change() {
    request "$@"
    if [[ $rows == *$'\nerror\t'* ]]; then printf '%s\n' "$rows" >&2; exit 1; fi
    has $'\nsuccess\t'
}

mkdir repo
cd repo
request status
has $'\nerror\tCannot open a Git working tree'
git init -qb main
request stage ../outside
has $'\nerror\tInvalid path'
request newBranch '' --bad
has $'\nerror\tEnter a valid new branch name'

file='notes [1]'
echo base > "$file"
request status
has $'\t??\tgit.untracked\t'"$file"
request untracked "$file"
has $'\nadd\t+base\t'
change stage "$file"
has $'\tA \tgit.staged\t'"$file"
change unstage "$file"
has $'\t??\tgit.untracked\t'"$file"
change stage "$file"
change commit 'initial revision'
has $'\nsuccess\tWorking tree clean'
request history
has $'\tgit.show\t'"$(git rev-parse HEAD)"
request show "$(git rev-parse HEAD)"
has $'\nadd\t+base\t'

change create topic
echo topic > "$file"
request unstaged "$file"
has $'\ndel\t-base\t'
change stage "$file"
request staged "$file"
has $'\nadd\t+topic\t'
change unstage "$file"
has $'\t M\tgit.unstaged\t'"$file"
change stage "$file"
change commit topic
change switch main
request branches
has $'\tgit.branch\ttopic'
change createTree scratch/test
tree=$PWD-vesper-scratch-test
has $'\thost.cd\t'"$tree"
[[ $(git -C "$tree" branch --show-current) == scratch/test ]]

echo main > "$file"
change stage "$file"
echo extra > extra
change stash
[[ ! -e extra && $(cat "$file") == base ]]
stash=$(git rev-parse refs/stash)
request stashes
has $'\tgit.stashShow\t'"$stash"
request stashShow "$stash"
has $'\nadd\t+extra\t'
change apply "$stash"
has $'\tM \tgit.staged\t'"$file"
[[ $(cat extra) == extra && $(git rev-parse refs/stash) == "$stash" ]]
change stage extra
change commit main

# Only file transport is permitted, including in the bridge's Git subprocesses.
git init -q --bare -b main "$HOME/origin.git"
git remote add origin "$HOME/origin.git"
change push
[[ $(git --git-dir="$HOME/origin.git" rev-parse main) == "$(git rev-parse HEAD)" ]]
git branch -q --set-upstream-to=origin/main
git clone -q "$HOME/origin.git" "$HOME/peer"
git -C "$HOME/peer" commit -qm upstream --allow-empty
git -C "$HOME/peer" push -q origin main
upstream=$(git -C "$HOME/peer" rev-parse HEAD)
change fetch
[[ $(git rev-parse origin/main) == "$upstream" && $(git rev-parse HEAD) != "$upstream" ]]
change pull
[[ $(git rev-parse HEAD) == "$upstream" ]]

request merge topic
has $'\nerror\tMerge not completed'
has $'\tUU\tgit.conflict\t'"$file"
request conflict "$file"
has $'\tconfirm:git.stage\t'"$file"
echo resolved > "$file"
change stage "$file"
change commit resolved
[[ $(git rev-parse HEAD^2) == "$(git rev-parse topic)" ]]
echo 'Git bridge checks passed'
