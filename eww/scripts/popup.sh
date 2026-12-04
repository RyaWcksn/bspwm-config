#!/bin/bash
# Small eww popups that close themselves.
#
#   popup.sh osd volume       volume OSD (media keys), closes after 1.5 s
#   popup.sh osd brightness   brightness OSD
#   popup.sh song             now-playing card (music.sh calls this on song change)
#   popup.sh rec on|off       recording indicator (record.sh calls this)
#
# In 省電力 mode eww is off: the OSD falls back to a dunst progress bar,
# the others are skipped (the bar still shows ● 録画).

run="${XDG_RUNTIME_DIR:-/tmp}"
TOGGLE="$HOME/.config/eww/scripts/toggle.sh"

light() { [[ $(cat "$HOME/.config/bspwm/session.mode" 2>/dev/null) == light ]]; }
alive() { pgrep -x eww >/dev/null && timeout 1 eww ping >/dev/null 2>&1; }
e() { timeout 2 eww "$@"; }
is_open() { e active-windows 2>/dev/null | grep -q "^$1:"; }
now_ms() { echo $(( $(date +%s%N) / 1000000 )); }

# Start the daemon through toggle.sh, the only place that starts eww.
need_daemon() { alive || "$TOGGLE" daemon; }

# show <window> <ms>: open (if needed) and (re)arm its close timer.
show() {
    local w=$1 ms=$2
    echo $(( $(now_ms) + ms )) > "$run/eww-$w.until"
    is_open "$w" || e open "$w" --screen "$(bspc query -M -m focused --names)" >/dev/null 2>&1
    # one closer per window; it keeps waiting while key presses push the time back
    (
        flock -n 8 || exit 0
        while :; do
            until=$(cat "$run/eww-$w.until" 2>/dev/null || echo 0)
            (( $(now_ms) >= until )) && break
            sleep 0.2
        done
        e close "$w" >/dev/null 2>&1
    ) 8>"$run/eww-$w.closer" >/dev/null 2>&1 &
    disown
}

osd() {
    local kind=$1 pct muted=false glyph label
    case $kind in
        volume)
            read -r _ vol rest < <(wpctl get-volume @DEFAULT_AUDIO_SINK@)
            pct=$(awk -v v="$vol" 'BEGIN { printf "%d", v * 100 + 0.5 }')
            [[ $rest == *MUTED* ]] && muted=true
            glyph="音"; label="音量" ;;
        brightness)
            pct=$(brightnessctl -m | cut -d, -f4 | tr -d %)
            glyph="光"; label="明るさ" ;;
        *) exit 1 ;;
    esac

    if light; then
        local txt="$label $pct%"; [[ $muted == true ]] && txt="$label 消音"
        dunstify -r 9940 -a OSD -h "int:value:$pct" -t 1500 "$txt"
        return
    fi
    need_daemon || return
    e update osd="{\"kind\":\"$kind\",\"glyph\":\"$glyph\",\"label\":\"$label\",\"pct\":$pct,\"muted\":$muted}"
    show osd 1500
}

song() {
    light && return
    alive || return                                   # music.sh runs inside eww anyway
    [[ $(e get dash_open) == true ]] && return        # the dashboard already shows it
    [[ $(mpc status '%state%' 2>/dev/null) == playing ]] || return
    show toast 4000
}

rec() {
    light && return
    case $1 in
        on)  need_daemon || return
             e update rec_on=true
             is_open rec || e open rec --screen "$(bspc query -M -m focused --names)" >/dev/null 2>&1 ;;
        off) alive || return
             e close rec >/dev/null 2>&1; e update rec_on=false ;;
    esac
}

case $1 in
    osd)  osd "$2" ;;
    song) song ;;
    rec)  rec "$2" ;;
    *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
