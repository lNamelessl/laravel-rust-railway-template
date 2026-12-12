#!/bin/sh
# Build instrumentation for the Laravel Rust Railway starter.
#
#   build-metrics.sh LABEL COMMAND [ARGUMENTS...]
#
# Runs COMMAND, lets its output through, and then prints one line with how long the
# command took and how much memory the build step used while it ran. A Docker build can
# only report these numbers in the build log, so this script prints them there:
#
#   [build-metrics] application: 25 s wall, exit 0, cpus 4 x <cpu model>, memory peak 491 MB (cgroup) / 705 MB (processes added up), cgroup limit none, memory.peak 515 MB, cgroup 0::/
#
# Two memory figures are printed, because a RUN step may see the host's cgroup or its own:
#
#   cgroup                the high-water mark of /sys/fs/cgroup/memory.current, sampled twice a second
#   processes added up    the high-water mark of the resident memory of every process, added up
#
# The cgroup limit is what this step is allowed to use, when the builder states one.
set -u

label="$1"
shift

cgroup=/sys/fs/cgroup
samples="/tmp/build-metrics-$label.samples"
rss="/tmp/build-metrics-$label.rss"

read_or_empty() { cat "$1" 2>/dev/null; }
mb() { awk -v b="${1:-0}" 'BEGIN { if (b == "") b = 0; printf "%d", b / 1048576 }'; }

# All the processes' resident memory, in bytes.
resident_total() {
    total=0
    for f in /proc/[0-9]*/status; do
        kb=$(awk '$1 == "VmRSS:" { print $2; exit }' "$f" 2>/dev/null)
        [ -n "$kb" ] && total=$((total + kb))
    done
    echo $((total * 1024))
}

: > "$samples"
: > "$rss"
(
    while :; do
        read_or_empty "$cgroup/memory.current" >> "$samples"
        resident_total >> "$rss"
        sleep 0.5
    done
) &
sampler=$!

started=$(date +%s)
"$@"
status=$?
finished=$(date +%s)

kill "$sampler" 2>/dev/null
wait "$sampler" 2>/dev/null

peak=$(sort -n "$samples" | tail -n 1)
peak_rss=$(sort -n "$rss" | tail -n 1)
limit=$(read_or_empty "$cgroup/memory.max")
own_peak=$(read_or_empty "$cgroup/memory.peak")
cpu=$(awk -F': ' '/model name|^cpu +:|^(Hardware|Model) +:/ { print $2; exit }' /proc/cpuinfo 2>/dev/null | sed 's/  */ /g')

case "$limit" in
    ''|max) limit_text="none" ;;
    *) limit_text="$(mb "$limit") MB" ;;
esac

echo "[build-metrics] ${label}: $((finished - started)) s wall, exit ${status}, cpus $(nproc) x ${cpu:-unknown}, memory peak $(mb "$peak") MB (cgroup) / $(mb "$peak_rss") MB (processes added up), cgroup limit ${limit_text}, memory.peak $(mb "$own_peak") MB, cgroup $(read_or_empty /proc/self/cgroup | head -n 1)"

exit "$status"
