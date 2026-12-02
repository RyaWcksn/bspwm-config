#!/bin/bash
# Low battery alert via dunst. Started from bspwmrc.

alarm="$HOME/.config/bspwm/assets/gundam_warning.mp3"
icon="$HOME/.config/bspwm/assets/battery.png"
warning_level=15     # alert below this percentage
check_interval=60    # seconds between checks
bat=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1)

# Single instance: kill any previous copy (e.g. after `bspc wm -r`)
pidfile="${XDG_RUNTIME_DIR:-/tmp}/low_batt.pid"
[ -f "$pidfile" ] && kill "$(cat "$pidfile")" 2>/dev/null
echo $$ > "$pidfile"

[ -z "$bat" ] && { echo "No battery found"; exit 1; }

notified=0
while true; do
  level=$(cat "$bat/capacity")
  status=$(cat "$bat/status")   # Charging / Discharging / Full / Not charging

  if [ "$status" = "Discharging" ] && [ "$level" -lt "$warning_level" ]; then
    # replace the same notification instead of stacking new ones
    dunstify -u critical -r 9915 -i "$icon" \
      " Low battery: ${level}%" "$USER-sama, $HOSTNAME's battery is running low. Plug in!"
    # play sound once per low-battery episode (not every check)
    if [ "$notified" -eq 0 ]; then
      mpv --no-video --really-quiet "$alarm" >/dev/null 2>&1 &
      notified=1
    fi
  else
    if [ "$notified" -eq 1 ]; then
      dunstify -C 9915   # close the alert once charging
      notified=0
    fi
  fi

  sleep "$check_interval"
done
