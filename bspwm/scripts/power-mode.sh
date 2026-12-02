#!/bin/bash
# Rofi power mode picker (tuned + tuned-ppd)
#   Plugged in : choose "battery" or "performance"
#   Unplugged  : only "battery"
#
# Profiles are set through tuned-ppd's D-Bus API, so tuned's battery_detection
# still applies: on battery, even "performance" maps to laptop-battery-powersave.

THEME="$HOME/.config/rofi/spotlight.rasi"
ICON="$HOME/.config/bspwm/assets/crop_fuyuko.jpg"
AC_ONLINE="/sys/class/power_supply/AC/online"

PPD=(net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles)

get_ppd() {
	busctl get-property "${PPD[@]}" ActiveProfile 2>/dev/null | awk -F'"' '{print $2}'
}

set_ppd() {
	busctl set-property "${PPD[@]}" ActiveProfile s "$1"
}

current_mode() {
	case "$(get_ppd)" in
		performance) echo "performance" ;;
		*)           echo "battery" ;;
	esac
}

plugged=0
[[ -r "$AC_ONLINE" && "$(cat "$AC_ONLINE")" == "1" ]] && plugged=1

current=$(current_mode)
tuned_profile=$(tuned-adm active 2>/dev/null | awk -F': ' '{print $2}')

if (( plugged )); then
	options="battery\nperformance"
	prompt="Power (AC) [$current]:"
else
	options="battery"
	prompt="Power (on battery) [$current]:"
fi

choice=$(echo -e "$options" | rofi -dmenu -i -p "$prompt" -mesg "tuned: $tuned_profile" -theme "$THEME")

if [[ -z "$choice" ]]; then
	echo "Nothing selected. Exiting."
	exit 0
fi

case "$choice" in
	battery)     target="power-saver" ;;
	performance)
		if (( ! plugged )); then
			notify-send "Power Mode" "Performance is only available when plugged in" -i "$ICON" -t 4000
			exit 1
		fi
		target="performance"
		;;
	*)
		notify-send "Power Mode" "Unknown option: $choice" -i "$ICON" -t 4000
		exit 1
		;;
esac

if ! err=$(set_ppd "$target" 2>&1); then
	notify-send "Power Mode" "Failed to switch: $err" -i "$ICON" -t 6000
	exit 1
fi

sleep 0.5
tuned_profile=$(tuned-adm active 2>/dev/null | awk -F': ' '{print $2}')
notify-send "Power Mode" "Switched to $choice (tuned: $tuned_profile)" -i "$ICON" -t 4000
echo "Switched to $choice (tuned: $tuned_profile)"
