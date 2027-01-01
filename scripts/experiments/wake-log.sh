#!/bin/sh
# Log why the phone wakes from sleep. Needs no root, changes nothing, writes only its log file.
#   wake-log.sh start            log in the background until "stop" or a restart
#   wake-log.sh stop
#   wake-log.sh report FROM TO   times as HH:MM, today: wakes per cause, sleep share, charge used
set -eu
dir=${WAKE_LOG_DIR:-$HOME/a50-next} sys=${WAKE_LOG_SYS:-/sys}
log=$dir/wake-log.txt
case ${1:-} in
start)
    systemd-run --user --quiet --unit=a50-wake-log sh "$(readlink -f "$0")" run
    sleep 1; systemctl --user is-active a50-wake-log ;;
stop) systemctl --user stop a50-wake-log ;;
run)
    b=$sys/class/power_supply/battery
    # epoch, seconds asleep, charge in uAh, charger state, cause
    dmesg -W | sed -un '/EXYNOS/d; s/^.*\(Resume caus.*\|Abort: .*\)$/\1/p' | while read -r cause; do
        read -r _ slept < $sys/kernel/wakeup_reasons/last_suspend_time || slept=0
        echo "$(date +%s) $slept $(cat $b/charge_counter) $(cat $b/status | tr -d ' ') $cause" >> "$log"
    done ;;
report)
    awk -v a="$(date -d "$2" +%s)" -v z="$(date -d "$3" +%s)" '
        $1 < a || $1 >= z { next }
        { if (first == "") first = $3; last = $3; if ($4 == "Charging") plugged = 1
          if ($5 != "Abort:" && $2 != prev) { n++; slept += $2; prev = $2 } # one wake can have two causes
          $1 = $2 = $3 = $4 = ""; sub(/^ +/, ""); c[$0]++ }
        END { if (first == "") { print "no wakes logged"; exit }
          printf "%d wakes, %.0f an hour, %.0f %% asleep, %.1f mAh used%s\n", n, n * 3600 / (z - a),
              100 * slept / (z - a), (first - last) / 1000, plugged ? " (CHARGER WAS CONNECTED)" : ""
          for (k in c) print c[k], k | "sort -rn" }' "$log" ;;
*) sed -n '2,5p' "$0"; exit 1 ;;
esac
