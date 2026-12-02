#!/bin/bash
# Low battery alert via dunst. Started from bspwmrc.
#   below 15%: critical notification + sound (once per low-battery episode)
#   at 5% or less: 60 s countdown, then suspend unless you plug in
#                  (avoids the battery dying = unsafe shutdown)

alarm="$HOME/.config/bspwm/assets/gundam_warning.mp3"
icon="$HOME/.config/bspwm/assets/battery.png"
warning_level=15     # alert below this percentage
suspend_level=5      # suspend at or below this percentage
grace=60             # seconds to plug in before suspending
check_interval=60    # seconds between checks (30 s once the battery is low)
bat=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1)

# Single instance: kill any previous copy (e.g. after `bspc wm -r`)
pidfile="${XDG_RUNTIME_DIR:-/tmp}/low_batt.pid"
[ -f "$pidfile" ] && kill "$(cat "$pidfile")" 2>/dev/null
echo $$ > "$pidfile"

[ -z "$bat" ] && { echo "No battery found"; exit 1; }

discharging() { [ "$(cat "$bat/status")" = "Discharging" ]; }

# Count down, return 0 to suspend, 1 if the charger was plugged in
countdown() {
  local left=$grace
  while [ "$left" -gt 0 ]; do
    discharging || return 1
    dunstify -u critical -r 9915 -i "$icon" -h "int:value:$(( left * 100 / grace ))" \
      " Battery critical: $(cat "$bat/capacity")%" "Suspending in ${left}s. Plug in to cancel."
    sleep 5
    left=$(( left - 5 ))
  done
  discharging
}

notified=0
while true; do
  level=$(cat "$bat/capacity")

  if discharging && [ "$level" -le "$suspend_level" ]; then
    mpv --no-video --really-quiet "$alarm" >/dev/null 2>&1 &
    if countdown; then
      dunstify -C 9915
      systemctl suspend          # xss-lock locks the screen before sleeping
      sleep 30                   # after resume: give time to plug in before re-checking
    else
      dunstify -u normal -r 9915 -i "$icon" "Charging" "Suspend cancelled."
    fi
    notified=1
  elif discharging && [ "$level" -lt "$warning_level" ]; then
    # replace the same notification instead of stacking new ones
    dunstify -u critical -r 9915 -i "$icon" \
      " Low battery: ${level}%" "$USER-sama, $HOSTNAME's battery is running low. Plug in!"
    # play sound once per low-battery episode (not every check)
    if [ "$notified" -eq 0 ]; then
      mpv --no-video --really-quiet "$alarm" >/dev/null 2>&1 &
      notified=1
    fi
  elif [ "$notified" -eq 1 ]; then
    dunstify -C 9915   # close the alert once charging
    notified=0
  fi

  if discharging && [ "$level" -lt "$warning_level" ]; then sleep 30; else sleep "$check_interval"; fi
done
