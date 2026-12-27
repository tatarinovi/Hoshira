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
read -r begin before born < <(sample)
gpu=""
if command -v nvidia-smi >/dev/null; then
    gpu=$(timeout "$duration" nvidia-smi pmon -s um -c "$duration" 2>/dev/null || :)
fi
# При отсутствии драйвера или раннем выходе pmon выдерживаем всё окно измерения.
sleep "$(awk -v t="$begin" -v d="$duration" '{print (t+d>$1 ? t+d-$1 : 0)}' /proc/uptime)"
read -r end after current < <(sample)
[[ $born == "$current" ]] || { echo "PID использован повторно" >&2; exit 1; }
awk -v pid="$pid" -v elapsed="$(awk -v b="$begin" -v e="$end" 'BEGIN{print e-b}')" \
    -v ticks="$((after-before))" -v hz="$(getconf CLK_TCK)" '
    $1=="Rss:" {rss=$2}
    $1=="Pss:" {pss=$2}
    $2==pid && $1~/^[0-9]+$/ {
        if ($4~/^[0-9]+$/) {sm+=$4; count++}
        if ($10~/^[0-9]+$/ && $10+0>vram+0) vram=$10
    }
    END {
        printf "{\"pid\":%d,\"seconds\":%.2f,\"cpu_percent\":%.2f,\"rss_kib\":%d,\"pss_kib\":%d,",pid,elapsed,ticks*100/(hz*elapsed),rss,pss
        printf "\"nvidia_sm_percent\":%s,\"nvidia_peak_mib\":%s}\n",count ? sprintf("%.2f",sm/count) : "null",vram ? vram : "null"
    }' "/proc/$pid/smaps_rollup" - <<<"$gpu"
