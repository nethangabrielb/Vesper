#!/bin/bash
# Run under Ubuntu: timeout 10 bash test.sh /absolute/path/to/vesper-pty
set -euo pipefail
bin=$(realpath "$1")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME=$work SENTINEL=present
cd "$work"

# Send a split length, binary payload, split resize and two coalesced frames.
coproc RAW { exec "$bin" 23 79 /bin/sh -c '
    stty raw -echo
    printf "%s|%s|%s|%s|%s|%s|" "$TERM" "$COLORTERM" "$SENTINEL" "$PWD" "$0" "$1"
    stty size
    head -c3
    head -c4
    stty size
    exit 37
' zero 'a b'; }
pid=$RAW_PID
exec 3>&"${RAW[1]}" 4<&"${RAW[0]}"
IFS= read -r -t 3 line <&4
[[ $line == "xterm-256color|truecolor|present|$PWD|zero|a b|23 79" ]]
printf '\003\000' >&3
sleep .02
printf '\000\000a\000' >&3
sleep .02
printf 'b\000\000\000\000\037' >&3
sleep .02
printf '\000\144\000\000\000\000\000\002\000\000\000cd\002\000\000\000ef' >&3
cat <&4 >actual
status=0
wait "$pid" || status=$?
[[ $status == 37 ]]
printf 'a\000bcdef31 100\n' >expected
cmp actual expected
exec 3>&- 4<&-

# A terminal VINTR byte signals the foreground process group.
coproc INT { exec "$bin" 25 80 /bin/sh -c 'trap "exit 42" INT; stty -echo; echo ready; read answer'; }
pid=$INT_PID
IFS= read -r -t 3 line <&"${INT[0]}"
printf '\001\000\000\000\003' >&"${INT[1]}"
status=0
wait "$pid" || status=$?
[[ $status == 42 ]]

# Backpressure across multiple reads must not duplicate or truncate paste bytes.
{
    printf '\033[200~'
    awk 'BEGIN { for(i=0; i<32768; ++i) print "α-beta" }'
    printf '\033[201~'
} >expected
coproc PASTE { exec "$bin" 25 80 /bin/sh -c 'stty raw -echo; echo ready; head -c 262156 >received'; }
pid=$PASTE_PID
exec 3>&"${PASTE[1]}" 4<&"${PASTE[0]}"
IFS= read -r -t 3 line <&4
[[ $line == ready ]]
printf '\014\000\004\000' >&3
cat expected >&3
wait "$pid"
exec 3>&- 4<&-
cmp expected received

# Drain beyond both pump buffers, including NULs, even on immediate stdin EOF.
head -c 262144 /dev/zero >expected
"$bin" 25 80 /bin/cat expected </dev/null >actual
cmp actual expected

# An incomplete frame followed by EOF must hang up and reap the slave.
status=0
printf '\004\000' | "$bin" 25 80 /bin/sh -c 'echo $$ >pid; exec sleep 30' || status=$?
[[ $status == 129 ]]
[[ -s pid ]]
if kill -0 "$(<pid)" 2>/dev/null; then exit 1; fi
