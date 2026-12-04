#!/bin/bash
# Session mode: 通常 (normal) or 省電力 (very light, lowest power draw).
#
#   session-mode.sh          rofi menu (super + F9)
#   session-mode.sh normal   everything on
#   session-mode.sh light    strip the session down to save power
#   session-mode.sh init     used by bspwmrc: start whatever the saved mode needs
#   session-mode.sh status   print the current mode
#
# Very light stops the optional extras below (incl. touchpad gestures), turns
# Bluetooth off, disconnects WARP, stops Docker containers (not restarted), dims to 40% and switches the CPU
# to power-saver. Normal mode restores each of them as it was.
# Kept in both modes: sxhkd, polybar, dunst, screen lock, low-battery suspend,
# the battery logger, the wallpaper.
#
# The mode is remembered in ~/.config/bspwm/session.mode, so it survives
# reboots and bspwm restarts (super + alt + r).

STATE="$HOME/.config/bspwm/session.mode"
PREV="${XDG_CACHE_HOME:-$HOME/.cache}/session-mode"   # values to restore in normal mode
THEME="$HOME/.config/rofi/spotlight.rasi"
ICON="$HOME/.config/bspwm/assets/battery.png"
PPD=(net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles)

current() { cat "$STATE" 2>/dev/null || echo normal; }
notify() { dunstify -r 9920 -i "$ICON" "Session mode" "$1" -t 4000 2>/dev/null; }

get_ppd() { busctl get-property "${PPD[@]}" ActiveProfile 2>/dev/null | awk -F'"' '{print $2}'; }
set_ppd() { busctl set-property "${PPD[@]}" ActiveProfile s "$1" 2>/dev/null; }

# Bar indicator (polybar module "session"): empty in normal mode.
update_bar() { polybar-msg action session hook 0 >/dev/null 2>&1; }

# ---- the optional extras -------------------------------------------------------
start_extras() {
    exec 3>&1 4>&2 >/dev/null 2>&1    # the daemons are chatty; keep their output out of logs
    pgrep -x picom >/dev/null || { picom --config "$HOME/.config/picom/picom.conf" & }
    pgrep -x mpd >/dev/null || { mpd & }
    # eww (dashboard + popups) is started only through toggle.sh, which makes sure
    # there is exactly one daemon (two at once = stacked dashboards).
    "$HOME/.config/eww/scripts/toggle.sh" daemon &
    pgrep -f 'scripts/[s]wallow\.sh' >/dev/null || { "$HOME/.config/bspwm/scripts/swallow.sh" & }
    pgrep -u "$USER" -x touchegg >/dev/null || { touchegg & }     # pinch-to-zoom client
    pgrep -f '^python3 .*/[l]ibinput-gestures' >/dev/null || { libinput-gestures & }   # 3/4-finger swipes
    command -v clipmenud >/dev/null && { pgrep -x clipmenud >/dev/null || CM_SELECTIONS=clipboard clipmenud & }
    command -v gammastep >/dev/null && { pgrep -x gammastep >/dev/null || gammastep -l -6.2:106.8 -t 6500:3800 & }
    command -v unclutter >/dev/null && { pgrep -x unclutter >/dev/null || unclutter --timeout 3 --jitter 5 --ignore-scrolling & }
    xset s 300 300 dpms 300 300 300                               # screen off after 5 min idle
    exec 1>&3 2>&4 3>&- 4>&-
}

stop_extras() {
    pkill -x picom
    "$HOME/.config/eww/scripts/toggle.sh" force                  # closes the dashboard, stops eww
    pkill -f 'scripts/[s]wallow\.sh'
    pkill -u "$USER" -x touchegg
    pkill -f '^python3 .*/[l]ibinput-gestures'
    pkill -x clipmenud; pkill -x gammastep; pkill -x unclutter
    # mpd only when nothing is playing, so music keeps going
    [[ $(mpc status '%state%' 2>/dev/null) == playing ]] || pkill -x mpd
    xset s 120 120 dpms 120 120 120                               # screen off after 2 min idle
}

# ---- system tweaks (CPU profile, brightness, Bluetooth, WARP, Docker) ----------
# The value before light mode is saved once and restored by normal mode, so it
# survives reboots while in light mode. Messages for the notification go in $notes.
notes=""
save_once() { mkdir -p "$PREV"; [[ -f $PREV/$1 ]] || printf '%s' "$2" > "$PREV/$1"; }
take() { [[ -f $PREV/$1 ]] && { cat "$PREV/$1"; rm -f "$PREV/$1"; }; }

light_tweaks() {
    # CPU profile
    save_once ppd "$(get_ppd)"; set_ppd power-saver

    # Brightness: down to 40% (never raised if you're already lower)
    save_once brightness "$(brightnessctl get)"
    (( $(brightnessctl -m | cut -d, -f4 | tr -d %) > 40 )) && brightnessctl -q set 40%

    # Bluetooth: off, unless something is connected (e.g. headphones)
    if bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then
        if bluetoothctl devices Connected 2>/dev/null | grep -q .; then
            notes+=" Bluetooth kept on (a device is connected)."
        else
            save_once bluetooth on; bluetoothctl power off >/dev/null 2>&1
        fi
    fi

    # Cloudflare WARP: disconnect (reconnects in normal mode only if it was on)
    if timeout 5 warp-cli --accept-tos status 2>/dev/null | grep -q 'Status update: Connected'; then
        save_once warp on; timeout 10 warp-cli --accept-tos disconnect >/dev/null 2>&1
    fi

    # Docker: stop running containers. Normal mode does NOT start them again;
    # start the ones you need yourself (docker start / docker compose up).
    # Needs the docker group; the daemon itself keeps running (idle).
    if timeout 5 docker ps -q >/dev/null 2>&1; then
        local ids; ids=$(docker ps -q)
        [[ -n $ids ]] && setsid -f docker stop -t 10 $ids >/dev/null 2>&1
    elif pgrep -f '[c]ontainerd-shim' >/dev/null; then
        notes+=" Docker containers left running (no access: add yourself to the docker group)."
    fi
}

normal_tweaks() {
    local v
    v=$(take ppd)        && [[ -n $v ]] && set_ppd "$v"
    v=$(take brightness) && [[ -n $v ]] && brightnessctl -q set "$v"
    [[ $(take bluetooth) == on ]] && bluetoothctl power on >/dev/null 2>&1
    [[ $(take warp) == on ]] && timeout 10 warp-cli --accept-tos connect >/dev/null 2>&1
}

# ---- modes ---------------------------------------------------------------------
light() {
    echo light > "$STATE"
    stop_extras
    light_tweaks
    update_bar
}

normal() {
    echo normal > "$STATE"
    start_extras
    normal_tweaks
    update_bar
}

case ${1:-menu} in
    light)  light;  notify "省電力 — very light: extras off, CPU power-saver, 40% brightness.$notes" ;;
    normal) normal; notify "通常 — normal: everything back on" ;;
    init)   if [[ $(current) == light ]]; then stop_extras; light_tweaks; else start_extras; fi
            update_bar ;;
    status) current ;;
    menu)
        cur=$(current)
        mark() { [[ $cur == "$1" ]] && echo " ●"; }
        choice=$(printf '%s\n' "通常 — normal$(mark normal)" "省電力 — very light$(mark light)" |
                 rofi -dmenu -i -p "Session [$cur]:" \
                      -mesg "Very light: no picom, dashboard, gestures, swallowing, night light, clipboard history; Bluetooth &amp; WARP off; Docker stopped; 40% brightness; CPU power-saver; screen off after 2 min" \
                      -theme "$THEME") || exit 0
        case $choice in
            通常*)   [[ $cur == normal ]] || { normal; notify "通常 — normal: everything back on"; } ;;
            省電力*) [[ $cur == light ]]  || { light;  notify "省電力 — very light: extras off, CPU power-saver, 40% brightness.$notes"; } ;;
        esac
        ;;
    *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
