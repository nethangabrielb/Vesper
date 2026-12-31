#!/bin/bash
# Read only kernel counters and comm, never command lines or environments.
export LC_ALL=C PATH=/usr/bin:/bin
set -f
sample() {
    read -r _ user nice system idle wait irq soft steal _ < /proc/stat || return 1
    total=$((user + nice + system + idle + wait + irq + soft + steal))
    rest=$((idle + wait))
    read -r rx tx < <(awk 'NR>2 {sub(/^ +/,""); sub(/:/," "); if($1!="lo") {r+=$2;t+=$10}} END{printf "%.0f %.0f\n",r,t}' /proc/net/dev)
    read -r now _ < /proc/uptime
}
# Parse after the final ')' because comm can itself contain spaces and ')'.
proc_stat() {
    local stat tail
    stat=$(<"/proc/$1/stat") || return 1
    tail=${stat##*) }
    set -- $tail
    [[ ${20} =~ ^[0-9]+$ && $1 != Z ]] || return 1
    start=${20} group=$3 session=$4 tty=$5 foreground=$6 ticks=$((${12}+${13}))
    name=${stat#*(}
    name=${name%)*}
    name=${name//[^[:print:]]/?}
}
pane_group() {
    local file=/tmp/vesper-$UID/$VESPER_PANE_KEY.pty pid born sid device
    [[ $VESPER_PANE_KEY =~ ^[0-9]+-[0-9]+$ && -O ${file%/*} && ! -L ${file%/*} && -O $file && ! -L $file && -f $file ]] || return 1
    read -r pid born sid device < "$file" || return 1
    [[ $pid =~ ^[1-9][0-9]{0,8}$ && -O /proc/$pid/stat ]] || return 1
    proc_stat "$pid" && [[ $start == "$born" && $session == "$sid" && $tty == "$device" && $tty != 0 && $foreground -gt 0 ]]
}
pane_sample() {
    local start group session tty foreground ticks name pid pg rss key first last hz
    local pass sid_pane device_pane n=0 memory=0 elapsed=0 rows= anchor target
    local -A previous=()
    pane_group || return 1
    anchor="$start:$session:$tty:$foreground" target=$foreground sid_pane=$session device_pane=$tty
    hz=$(getconf CLK_TCK) || return 1
    read -r first _ < /proc/uptime
    for pass in before after; do
        while read -r pid pg rss; do
            [[ $pg == "$target" ]] || continue
            proc_stat "$pid" || continue
            [[ $group == "$target" && $session == "$sid_pane" && $tty == "$device_pane" ]] || continue
            key=$pid:$start
            if [[ $pass == before ]]; then
                previous[$key]=$ticks
                continue
            fi
            if [[ -v previous[$key] ]]; then (( elapsed += ticks - previous[$key] )); fi
            (( memory += rss ))
            if (( ++n <= 24 )); then
                printf -v rows '%sinfo\t%s  %s\t%d MiB RSS\n' "$rows" "$pid" "$name" "$((rss/1024))"
            fi
        done < <(ps -s "$sid_pane" -o pid=,pgid=,rss= --sort=-rss)
        [[ $pass == before ]] && sleep 0.18
    done
    read -r last _ < /proc/uptime
    (( n )) && pane_group && [[ "$anchor" == "$start:$session:$tty:$foreground" ]] || return 1
    printf 'section\tForeground process group\t%d processes   tmux shows client only\n' "$n"
    awk -v ticks="$elapsed" -v hz="$hz" -v dt="$last" -v t="$first" -v rss="$memory" 'BEGIN {
        if(dt>t) printf "info\tCPU (100%% per core)\t%.1f%%\n",100*ticks/hz/(dt-t)
        printf "info\tResident memory (sum of RSS)\t%.1f MiB\n",rss/1024
    }'
    printf '%s' "$rows"
    if (( n > 24 )); then printf 'info\tShowing largest 24\tTotals include all foreground processes\n'; fi
}
identity() {
    local start group session tty foreground ticks
    [[ $1 =~ ^[1-9][0-9]{0,8}$ && $1 != 1 && $1 != $$ && $1 != "$PPID" ]] || return 1
    proc_stat "$1" || return 1
    token="$1:$start:$name"
}
case $1 in
pulse.pane)
    pane_sample 2>/dev/null || printf 'warning\tPane unavailable or foreground changed\tRefresh with an active Linux terminal\n'
    ;;
pulse.overview)
    sample || exit 1
    t=$total i=$rest r=$rx s=$tx before=$now
    sleep 0.18
    sample || exit 1
    (( total > t )) && printf 'meter\tCPU\t%d%%\n' "$((100 - (rest-i)*100/(total-t)))"
    awk '/^MemTotal:/ {m=$2} /^MemAvailable:/ {a=$2} END{if(m) printf "meter\tMemory  %.1f / %.1f GiB\t%.0f%%\n", (m-a)/1048576,m/1048576,100*(m-a)/m}' /proc/meminfo
    df -Pk / . | awk 'NR>1 && !seen[$1]++ {printf "meter\tDisk %s  %.1f / %.1f GiB\t%s\n",$6,$3/1048576,$2/1048576,$5}'
    awk -v r="$((rx-r))" -v s="$((tx-s))" -v a="$before" -v b="$now" 'BEGIN{if(b>a) printf "info\tNetwork\t%.1f KiB/s in   %.1f KiB/s out\n",r/1024/(b-a),s/1024/(b-a)}'
    read -r one five fifteen tasks _ < /proc/loadavg
    printf 'info\tLoad (1, 5, 15 min)\t%s   %s   %s\ninfo\tRunning / total tasks\t%s\n' "$one" "$five" "$fifteen" "$tasks"
    ;;
pulse.processes)
    printf 'section\tProcesses by average CPU\tSelect to request termination (SIGTERM)\n'
    count=0
    while read -r pid cpu rss; do
        identity "$pid" 2>/dev/null || continue
        [[ ${name,,} == *"${3,,}"* || $pid == *"$3"* ]] || continue
        printf 'process\t%s  %s\t%s%% CPU   %d MiB\t%s\n' "$pid" "$name" "$cpu" "$((rss/1024))" "$token"
        (( ++count >= 180 )) && break
    done < <(ps -eo pid=,pcpu=,rss= --sort=-pcpu | head -4096)
    if (( !count )); then printf 'info\tNo matching processes\tFirst 4096 sampled\n'; fi
    ;;
pulse.terminate)
    pid=${2%%:*}
    if ! identity "$pid" 2>/dev/null || [[ $2 != "$token" ]]; then
        printf 'warning\tProcess changed or exited\tRefresh and select again\n'
    elif kill -TERM -- "$pid" 2>/dev/null; then
        printf 'success\tSIGTERM sent\t%s  %s\n' "$pid" "$name"
    else
        printf 'error\tCannot send SIGTERM\tProcess exited or permission denied\n'
    fi
    ;;
*) exit 2 ;;
esac
