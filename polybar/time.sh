#!/bin/bash
# Prints the Japanese day of the week whenever it changes.
# Used by polybar with tail = true. Checks the clock once a minute
# (sleep doesn't count suspended time, so one long sleep could go stale).

japanese_days=("日" "月" "火" "水" "木" "金" "土" "日")
last=""

while true; do
    day=$(date +%u)
    if [[ "$day" != "$last" ]]; then
        echo "${japanese_days[$day]}"
        last=$day
    fi
    sleep 60
done
