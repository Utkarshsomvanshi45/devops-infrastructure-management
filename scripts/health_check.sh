#!/usr/bin/env bash
# health_check.sh - InfraMonitor system and application health check.
# Usage: health_check.sh [-h]
# Env overrides: DISK_THRESHOLD MEM_THRESHOLD CPU_THRESHOLD (percent, default 80),
#                HEALTH_URL (default http://localhost/health), LOG_FILE
# Exit codes: 0 = OK, 1 = WARNING (threshold exceeded), 2 = CRITICAL (app down), 3 = script error

set -uo pipefail

DISK_THRESHOLD="${DISK_THRESHOLD:-80}"
MEM_THRESHOLD="${MEM_THRESHOLD:-80}"
CPU_THRESHOLD="${CPU_THRESHOLD:-80}"
HEALTH_URL="${HEALTH_URL:-http://localhost/health}"
LOG_FILE="${LOG_FILE:-/var/log/inframonitor/health_check.log}"
STATUS=0

usage() { sed -n '2,6p' "$0"; }

# Write a timestamped line to the terminal and the log file.
log() {
    local level="$1"; shift
    local line
    line="$(date '+%Y-%m-%d %H:%M:%S') [$level] $*"
    echo "$line"
    echo "$line" >> "$LOG_FILE" 2>/dev/null || true
}

# Keep the highest severity seen so far.
raise() { (( $1 > STATUS )) && STATUS=$1; return 0; }

init_log() {
    mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null || true
    if ! touch "$LOG_FILE" 2>/dev/null; then
        LOG_FILE="$HOME/inframonitor_health.log"
        if ! touch "$LOG_FILE" 2>/dev/null; then
            echo "ERROR: cannot write to any log file" >&2
            exit 3
        fi
        echo "NOTE: default log not writable, using $LOG_FILE" >&2
    fi
}

disk_usage() { df --output=pcent / 2>/dev/null | tail -n 1 | tr -dc '0-9'; }

mem_usage() { free 2>/dev/null | awk '/^Mem:/ {printf "%d", ($2-$7)/$2*100}'; }

# CPU busy percentage, sampled over one second from /proc/stat.
cpu_usage() {
    local u1 n1 s1 i1 w1 q1 sq1 st1 u2 n2 s2 i2 w2 q2 sq2 st2
    read -r _ u1 n1 s1 i1 w1 q1 sq1 st1 _ < /proc/stat
    sleep 1
    read -r _ u2 n2 s2 i2 w2 q2 sq2 st2 _ < /proc/stat
    local t1=$((u1+n1+s1+i1+w1+q1+sq1+st1)) t2=$((u2+n2+s2+i2+w2+q2+sq2+st2))
    local dt=$((t2-t1)) di=$(( (i2+w2) - (i1+w1) ))
    (( dt > 0 )) && echo $(( (dt-di)*100/dt ))
    return 0
}

check_metric() {
    local name="$1" value="$2" threshold="$3"
    if [[ ! "$value" =~ ^[0-9]+$ ]]; then
        log ERROR "$name: could not read value"
        raise 1
        return
    fi
    if (( value >= threshold )); then
        log WARNING "$name usage ${value}% >= threshold ${threshold}%"
        raise 1
    else
        log INFO "$name usage ${value}% (threshold ${threshold}%)"
    fi
}

check_app() {
    local out code rtime
    out="$(curl -s -o /dev/null --max-time 5 -w '%{http_code} %{time_total}' "$HEALTH_URL" 2>/dev/null)" || true
    read -r code rtime <<< "${out:-000 0}"
    if [[ "$code" == "200" ]]; then
        log INFO "App: $HEALTH_URL responded 200 in ${rtime}s"
    else
        log CRITICAL "App: $HEALTH_URL did not respond healthy (HTTP $code)"
        raise 2
    fi
}

main() {
    if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then usage; exit 0; fi
    init_log
    command -v curl >/dev/null || { log ERROR "curl is not installed"; exit 3; }
    local t
    for t in "$DISK_THRESHOLD" "$MEM_THRESHOLD" "$CPU_THRESHOLD"; do
        [[ "$t" =~ ^[0-9]+$ ]] || { log ERROR "Invalid threshold '$t' (must be an integer)"; exit 3; }
    done

    log INFO "===== health check started on $(hostname) ====="
    check_metric "Disk"   "$(disk_usage)" "$DISK_THRESHOLD"
    check_metric "Memory" "$(mem_usage)"  "$MEM_THRESHOLD"
    check_metric "CPU"    "$(cpu_usage)"  "$CPU_THRESHOLD"
    check_app

    case "$STATUS" in
        0) log INFO "Overall status: OK" ;;
        1) log WARNING "Overall status: WARNING" ;;
        *) log CRITICAL "Overall status: CRITICAL" ;;
    esac
    exit "$STATUS"
}

main "$@"
