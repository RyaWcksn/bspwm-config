#!/bin/bash
# Multi-monitor control for bspwm.
#
#   display.sh                 rofi menu
#   display.sh auto            apply the saved layout if an external monitor is connected,
#                              otherwise laptop only
#   display.sh laptop          laptop screen only
#   display.sh external        external monitor(s) only (laptop screen off)
#   display.sh extend [left|right|above|below]   laptop + external side by side
#   display.sh mirror          same picture on both
#   display.sh init            used by bspwmrc at startup (layout + desktops, no bar restart)
#   display.sh watch           hotplug listener: runs "auto" when a cable is (un)plugged
#   add --dry-run to any command to print the xrandr command instead of running it
#
# Desktops 一..十 are split across monitors: laptop gets the first half, the
# external monitor the second half (or all ten on a single screen).

DESKTOPS=(一 二 三 四 五 六 七 八 九 十)
CONF="$HOME/.config/bspwm/display.conf"     # remembers the last mode/position
THEME="$HOME/.config/rofi/spotlight.rasi"
ICON="$HOME/.config/bspwm/assets/crop_fuyuko.jpg"
DRY=0

notify() { dunstify -r 9919 -i "$ICON" "Display" "$1" -t 4000 2>/dev/null; }
run_xrandr() { if (( DRY )); then echo "xrandr $*"; else xrandr "$@"; fi; }

# saved preference
MODE=extend POSITION=right
[[ -f "$CONF" ]] && source "$CONF"
save() { (( DRY )) || printf 'MODE=%s\nPOSITION=%s\n' "$MODE" "$POSITION" > "$CONF"; }

# --- outputs ----------------------------------------------------------------------
xr=$(xrandr --query)
mapfile -t connected < <(awk '/ connected/{print $1}' <<< "$xr")
mapfile -t all_outputs < <(awk '/connected/{print $1}' <<< "$xr")
internal=$(printf '%s\n' "${connected[@]}" | grep -m1 -E '^(eDP|LVDS|DSI)')
mapfile -t externals < <(printf '%s\n' "${connected[@]}" | grep -vxF -- "${internal:-NONE}")

off_args() {   # --off for every output not in the given list
    local o keep=" $* "
    for o in "${all_outputs[@]}"; do [[ "$keep" == *" $o "* ]] || printf -- '--output %s --off ' "$o"; done
}

# highest resolution both outputs support (for mirroring)
common_mode() {
    awk -v a="$1" -v b="$2" '
        /^[A-Za-z]/ { out = $1; next }
        /^ +[0-9]+x[0-9]+/ { split($1, r, "x"); m[out, $1] = r[1] * r[2]; modes[$1] }
        END { best = ""; for (k in modes) if ((a, k) in m && (b, k) in m && m[a, k] > bm) { bm = m[a, k]; best = k }
              print best }' <<< "$xr"
}

# --- layouts ------------------------------------------------------------------------
# Move every desktop onto <monitor> before other screens are switched off, so
# bspwm never has to drop a monitor that still holds desktops (and windows).
evacuate_to() {
    (( DRY )) && { echo "(would move all desktops to $1)"; return; }
    bspc query -M -m "$1" >/dev/null 2>&1 || return 0
    local d m
    # a monitor must keep one desktop, so give each one being emptied a placeholder
    for m in $(bspc query -M --names); do
        [[ "$m" == "$1" ]] || bspc monitor "$m" -a "off-$m"
    done
    for d in $(bspc query -D --names); do
        [[ "$d" == off-* ]] && continue
        [[ "$(bspc query -M -d "$d" --names)" == "$1" ]] || bspc desktop "$d" -m "$1" 2>/dev/null
    done
}

layout_laptop() {
    [[ -n "$internal" ]] || { notify "No laptop screen found"; return 1; }
    evacuate_to "$internal"
    # shellcheck disable=SC2046
    run_xrandr --output "$internal" --auto --primary $(off_args "$internal")
}

layout_external() {
    (( ${#externals[@]} )) || { notify "No external monitor connected"; return 1; }
    # turn the external on first (if it isn't yet), move desktops there, then laptop off
    if ! (( DRY )) && ! bspc query -M -m "${externals[0]}" >/dev/null 2>&1; then
        xrandr --output "${externals[0]}" --auto --right-of "${internal:-${externals[0]}}" && sleep 1
    fi
    evacuate_to "${externals[0]}"
    local args=(--output "${externals[0]}" --auto --primary) prev=${externals[0]} e
    for e in "${externals[@]:1}"; do args+=(--output "$e" --auto --right-of "$prev"); prev=$e; done
    # shellcheck disable=SC2046
    run_xrandr "${args[@]}" $(off_args "${externals[@]}")
}

layout_extend() {
    (( ${#externals[@]} )) || { notify "No external monitor connected"; layout_laptop; return; }
    local pos=${1:-$POSITION} flag args prev e
    case "$pos" in left) flag=--left-of ;; above) flag=--above ;; below) flag=--below ;; *) pos=right; flag=--right-of ;; esac
    POSITION=$pos
    args=(--output "$internal" --auto --primary)
    prev=$internal
    for e in "${externals[@]}"; do args+=(--output "$e" --auto "$flag" "$prev"); prev=$e; done
    # shellcheck disable=SC2046
    run_xrandr "${args[@]}" $(off_args "$internal" "${externals[@]}")
}

layout_mirror() {
    (( ${#externals[@]} )) || { notify "No external monitor connected"; return 1; }
    local e=${externals[0]} mode
    mode=$(common_mode "$internal" "$e")
    if [[ -n "$mode" ]]; then
        # shellcheck disable=SC2046
        run_xrandr --output "$internal" --mode "$mode" --primary --output "$e" --mode "$mode" --same-as "$internal" \
                   $(off_args "$internal" "$e")
    else
        # no shared resolution: scale the external to the laptop's picture
        # shellcheck disable=SC2046
        run_xrandr --output "$internal" --auto --primary --output "$e" --auto --same-as "$internal" \
                   --scale-from "$(awk -v o="$internal" '$1==o{getline; print $1}' <<< "$xr")" \
                   $(off_args "$internal" "$e")
    fi
}

# --- desktops -------------------------------------------------------------------------
# Give each monitor its share of 一..十 (laptop first), create missing ones,
# and remove bspwm's default "Desktop" placeholders (windows on them are kept).
assign_desktops() {
    (( DRY )) && { echo "(would redistribute desktops)"; return; }
    local mons=() m i n per start d w first
    # laptop first, then the rest left-to-right
    mapfile -t mons < <(bspc query -M --names)
    if [[ -n "$internal" ]] && printf '%s\n' "${mons[@]}" | grep -qxF "$internal"; then
        mapfile -t mons < <(echo "$internal"; printf '%s\n' "${mons[@]}" | grep -vxF "$internal")
    fi
    n=${#mons[@]}; (( n )) || return
    per=$(( (${#DESKTOPS[@]} + n - 1) / n ))

    for (( i = 0; i < n; i++ )); do
        m=${mons[$i]}; start=$(( i * per ))
        local share=("${DESKTOPS[@]:$start:$per}")
        (( ${#share[@]} )) || continue
        for d in "${share[@]}"; do
            if bspc query -D -d "$d" >/dev/null 2>&1; then
                bspc desktop "$d" -m "$m" 2>/dev/null
            else
                bspc monitor "$m" -a "$d"
            fi
        done
        bspc monitor "$m" -o "${share[@]}" 2>/dev/null
    done

    # remove leftover desktops that aren't ours (e.g. "Desktop" on a new monitor)
    for d in $(bspc query -D --names); do
        printf '%s\n' "${DESKTOPS[@]}" | grep -qxF "$d" && continue
        m=$(bspc query -M -d "$d" --names)
        first=$(bspc query -D -m "$m" --names | grep -xF -f <(printf '%s\n' "${DESKTOPS[@]}") | head -1)
        for w in $(bspc query -N -d "$d" -n .window); do bspc node "$w" -d "$first"; done
        bspc desktop "$d" -r 2>/dev/null
    done
}

refresh_desktop_stuff() {
    (( DRY )) && return
    [[ -x "$HOME/.fehbg" ]] && "$HOME/.fehbg" &
    "$HOME/.config/polybar/launch.sh" >/dev/null 2>&1 &
}

apply() {   # apply <mode> [position]
    local mode=$1 ok=0
    case "$mode" in
        laptop)   layout_laptop   && ok=1 ;;
        external) layout_external && ok=1 ;;
        extend)   layout_extend "$2" && ok=1 ;;
        mirror)   layout_mirror   && ok=1 ;;
    esac
    (( ok )) || return 1
    sleep 1   # let bspwm see the new monitors
    assign_desktops
    [[ "$3" == "--no-refresh" ]] || refresh_desktop_stuff
}

auto() {   # auto [--no-refresh]
    if (( ${#externals[@]} )); then
        apply "$MODE" "$POSITION" "$1"
    else
        apply laptop "" "$1"
    fi
}

menu() {
    local opts=() choice
    if (( ${#externals[@]} )); then
        opts=("Extend right" "Extend left" "Extend above" "Mirror" "External only (${externals[*]})" "Laptop only")
    else
        opts=("Laptop only")
    fi
    choice=$(printf '%s\n' "${opts[@]}" | rofi -dmenu -i -p "Display:" -theme "$THEME" \
             -mesg "Connected: ${connected[*]}") || exit 0
    case "$choice" in
        "Extend right") MODE=extend POSITION=right ;;
        "Extend left")  MODE=extend POSITION=left ;;
        "Extend above") MODE=extend POSITION=above ;;
        Mirror)         MODE=mirror ;;
        External*)      MODE=external ;;
        "Laptop only")  apply laptop && notify "Laptop screen only"; exit ;;
        *) exit 0 ;;
    esac
    save
    apply "$MODE" "$POSITION" && notify "$choice"
}

# Hotplug: udev emits a drm "change" event when a cable is (un)plugged.
watch() {
    local pidfile="${XDG_RUNTIME_DIR:-/tmp}/display-watch.pid" last now
    [[ -f "$pidfile" ]] && kill "$(cat "$pidfile")" 2>/dev/null
    echo $$ > "$pidfile"
    last=$(xrandr --query | awk '/ connected/{print $1}' | xargs)
    exec 3< <(exec udevadm monitor --udev --subsystem-match=drm)
    local upid=$!
    trap 'kill $upid 2>/dev/null; exit' TERM INT EXIT
    while read -r line <&3; do
        [[ "$line" == *change* ]] || continue
        sleep 2                                 # events come in bursts; let it settle
        now=$(xrandr --query | awk '/ connected/{print $1}' | xargs)
        [[ "$now" == "$last" ]] && continue     # nothing was (un)plugged
        last=$now
        "$0" auto
        notify "Monitors: $now"
    done
}


args=()
for a in "$@"; do [[ "$a" == --dry-run ]] && DRY=1 || args+=("$a"); done
set -- "${args[@]}"

case "${1:-}" in
    "")       menu ;;
    auto)     auto ;;
    init)     auto --no-refresh ;;
    laptop)   apply laptop ;;
    external) MODE=external; save; apply external ;;
    extend)   MODE=extend; POSITION=${2:-$POSITION}; save; apply extend "$POSITION" ;;
    mirror)   MODE=mirror; save; apply mirror ;;
    watch)    watch ;;
    -h|--help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//' ;;
    *)        echo "unknown command: $1 (see --help)" >&2; exit 1 ;;
esac
