#!/bin/bash
# Drop-down terminal: first press opens it, later presses show/hide it.
# The window is a floating, sticky alacritty with instance name "scratchpad"
# (bspwmrc has the matching rule). Size: 60% x 55% of the focused monitor.

name=scratchpad
id=$(xdotool search --classname "^${name}$" 2>/dev/null | head -n1)

if [[ -z $id ]]; then
    alacritty --class "$name,$name" &
    for _ in $(seq 30); do   # wait up to 3 s for the window
        id=$(xdotool search --classname "^${name}$" 2>/dev/null | head -n1)
        [[ -n $id ]] && break
        sleep 0.1
    done
    [[ -n $id ]] || exit 1
    read -r mx my mw mh < <(bspc query -T -m focused | python3 -c \
        'import json,sys; r=json.load(sys.stdin)["rectangle"]; print(r["x"], r["y"], r["width"], r["height"])')
    w=$(( mw * 60 / 100 )); h=$(( mh * 55 / 100 ))
    xdotool windowsize "$id" "$w" "$h" windowmove "$id" $(( mx + (mw - w) / 2 )) $(( my + (mh - h) / 2 ))
    exit 0
fi

# Toggle: hide if visible and focused, otherwise bring it to this desktop and focus it.
if [[ $(bspc query -N -n focused) == "$(printf '0x%08X' "$id")" ]]; then
    bspc node "$id" -g hidden=on
else
    bspc node "$id" -g hidden=off -d focused -f
fi
