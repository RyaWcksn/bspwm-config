#!/bin/bash
# Start one polybar per connected monitor (MONITOR is read by [bar/bar]).
# Safe to call from several places at once (startup, theme.sh, display.sh):
# a lock makes overlapping calls wait instead of starting duplicate bars.

exec 9>"${XDG_RUNTIME_DIR:-/tmp}/polybar-launch.lock"
flock 9

pkill -x polybar
while pgrep -x polybar >/dev/null; do sleep 0.2; done

log="${XDG_RUNTIME_DIR:-/tmp}/polybar.log"
: > "$log"
for m in $(polybar --list-monitors | cut -d: -f1); do
    MONITOR=$m setsid -f polybar --reload -c ~/.config/polybar/config.ini bar >>"$log" 2>&1
done
