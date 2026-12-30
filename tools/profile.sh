#!/usr/bin/env bash
# Снимок потребления процесса Linux. CPU в процентах одного логического ядра.
set -euo pipefail
export LC_ALL=C
pid=${1:-}
duration=${2:-5}
if [[ ! $pid =~ ^[1-9][0-9]*$ || ! $duration =~ ^([1-9]|[1-5][0-9]|60)$ || $# -gt 2 ]]; then
    echo "Использование: $0 PID [секунды 1..60]" >&2
    exit 2
fi
sample() {
    awk 'NR==1 {time=$1; next} {sub(/^.*\) /,""); print time,$12+$13,$20}' /proc/uptime "/proc/$pid/stat"
}
# Linux does not always expose schedstats wakeups. Voluntary switches are
# a separate proxy. Match surviving TIDs instead of subtracting process sums.
switches() {
    awk '/^Pid:/ {id=$2} /^voluntary_ctxt_switches:/ {print id,$2}' "/proc/$pid/task/"*/status 2>/dev/null || :
}
start_switches=$(switches)
read -r begin before born < <(sample)
gpu=""
if [[ ${HOSHIRA_PROFILE_GPU:-1} == 1 ]] && command -v nvidia-smi >/dev/null; then
    gpu=$(timeout "$duration" nvidia-smi pmon -s um -c "$duration" 2>/dev/null || :)
fi
# При отсутствии драйвера или раннем выходе pmon выдерживаем всё окно измерения.
sleep "$(awk -v t="$begin" -v d="$duration" '{print (t+d>$1 ? t+d-$1 : 0)}' /proc/uptime)"
read -r end after current < <(sample)
[[ $born == "$current" ]] || { echo "PID использован повторно" >&2; exit 1; }
elapsed=$(awk -v b="$begin" -v e="$end" 'BEGIN{print e-b}')
rate=$(awk -v t="$elapsed" '
    $0=="-" {second=1; next}
    !second && NF==2 {before[$1]=$2; next}
    NF==2 && $1 in before && $2>=before[$1] {sum+=$2-before[$1]; matched++}
    END {print matched ? sprintf("%.1f",sum/t) : "null"}' <<<"$start_switches
-
$(switches)")
group=$(awk -F: '$1=="0" {print $3}' "/proc/$pid/cgroup")
count=null
memory=null
if [[ $group == /* && $group != *..* && -r /sys/fs/cgroup$group/cgroup.procs ]]; then
    count=$(wc -l <"/sys/fs/cgroup$group/cgroup.procs")
    memory=$(cat "/sys/fs/cgroup$group/memory.current" 2>/dev/null || echo null)
fi
threads=$(awk '/^Threads:/ {print $2}' "/proc/$pid/status")
fds=$(find "/proc/$pid/fd" -mindepth 1 -maxdepth 1 -printf . | wc -c)
awk -v rate="$rate" -v threads="$threads" -v fds="$fds" -v processes="$count" -v memory="$memory" -v pid="$pid" -v elapsed="$elapsed" \
    -v ticks="$((after-before))" -v hz="$(getconf CLK_TCK)" '
    $1=="Rss:" {rss=$2}
    $1=="Pss:" {pss=$2}
    $1=="SwapPss:" {swap=$2}
    $2==pid && $1~/^[0-9]+$/ {
        samples++
        if ($4~/^[0-9]+$/) {sm+=$4; count++}
        if ($10~/^[0-9]+$/ && $10+0>vram+0) vram=$10
    }
    END {
        printf "{\"threads\":%d,\"fds\":%d,",threads,fds
        printf "\"voluntary_switches_per_second\":%s,\"swap_pss_kib\":%d,",rate,swap
        printf "\"cgroup_processes\":%s,\"cgroup_memory_bytes\":%s,",processes,memory
        printf "\"pid\":%d,\"seconds\":%.2f,\"cpu_percent\":%.2f,\"rss_kib\":%d,\"pss_kib\":%d,",pid,elapsed,ticks*100/(hz*elapsed),rss,pss
        printf "\"nvidia_sm_samples\":%d,\"nvidia_samples\":%d,",count,samples
        printf "\"nvidia_sm_percent\":%s,\"nvidia_peak_mib\":%s}\n",count ? sprintf("%.2f",sm/count) : "null",vram ? vram : "null"
    }' "/proc/$pid/smaps_rollup" - <<<"$gpu"
