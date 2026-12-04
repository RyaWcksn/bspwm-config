#!/bin/bash
# Quick toggles row on the dashboard.
#   toggles.sh          print the current states as JSON (polled while the dashboard is open)
#   toggles.sh <name>   flip one: wifi | bt | warp | night | dnd | mode
# After flipping, the new states are pushed to eww straight away.

state() {
    local wifi bt warp night dnd mode has_night=false
    [[ $(nmcli radio wifi 2>/dev/null) == enabled ]] && wifi=true || wifi=false
    bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && bt=true || bt=false
    timeout 2 warp-cli --accept-tos status 2>/dev/null | grep -q 'Status update: Connected' && warp=true || warp=false
    command -v gammastep >/dev/null && has_night=true
    pgrep -x gammastep >/dev/null && night=true || night=false
    [[ $(dunstctl is-paused 2>/dev/null) == true ]] && dnd=true || dnd=false
    [[ $(cat "$HOME/.config/bspwm/session.mode" 2>/dev/null) == light ]] && mode=true || mode=false
    printf '{"wifi":%s,"bt":%s,"warp":%s,"night":%s,"has_night":%s,"dnd":%s,"light":%s}\n' \
        "$wifi" "$bt" "$warp" "$night" "$has_night" "$dnd" "$mode"
}

flip() {
    local s; s=$(state)
    on() { [[ $(jq -r ".$1" <<<"$s") == true ]]; }
    case $1 in
        wifi)  if on wifi; then nmcli radio wifi off; else nmcli radio wifi on; fi ;;
        bt)    if on bt; then bluetoothctl power off; else bluetoothctl power on; fi ;;
        warp)  if on warp; then warp-cli --accept-tos disconnect; else warp-cli --accept-tos connect; fi ;;
        night) command -v gammastep >/dev/null || {
                   notify-send -a Dashboard "夜 night light" "gammastep isn't installed: sudo pacman -S gammastep"; return; }
               if on night; then pkill -x gammastep
               else setsid -f gammastep -l -6.2:106.8 -t 6500:3800 >/dev/null 2>&1; fi ;;
        dnd)   dunstctl set-paused toggle ;;
        mode)  # 省電力 stops eww (and this dashboard) — run it detached
               if on light; then setsid -f "$HOME/.config/bspwm/scripts/session-mode.sh" normal
               else setsid -f "$HOME/.config/bspwm/scripts/session-mode.sh" light; fi
               return ;;
    esac >/dev/null 2>&1
    sleep 0.3
    timeout 2 eww update toggles="$(state)" >/dev/null 2>&1
}

case ${1:-} in
    "") state ;;
    wifi|bt|warp|night|dnd|mode) flip "$1" ;;
    *) exit 1 ;;
esac
