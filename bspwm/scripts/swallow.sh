#!/bin/bash
# Terminal swallowing for bspwm.
# When an app from the list below is started from a terminal, the terminal is
# hidden and the app takes its place; closing the app brings the terminal back.
# Only these apps swallow, so launching e.g. Chrome from a terminal is unaffected.

SWALLOW='^(mpv|sxiv|nsxiv|feh|imv|zathura|org\.pwmt\.zathura|evince|okular|libreoffice.*|soffice|gimp.*|display)$'
TERMINALS='^(alacritty|kitty|st|xterm|urxvt|foot)$'
state="${XDG_RUNTIME_DIR:-/tmp}/bspwm-swallow"
mkdir -p "$state"
rm -f "$state"/*

wm_class() {  # print "instance class" in lower case
    xprop -id "$1" WM_CLASS 2>/dev/null | sed -n 's/.*= "\([^"]*\)", "\([^"]*\)".*/\1 \2/p' | tr 'A-Z' 'a-z'
}

wm_pid() { xprop -id "$1" _NET_WM_PID 2>/dev/null | awk '{print $3}'; }

# Find a terminal window that is an ancestor of process $1.
terminal_for_pid() {
    local pid=$1 win
    while [[ -n $pid && $pid -gt 1 ]]; do
        pid=$(awk '{print $4}' "/proc/$pid/stat" 2>/dev/null) || return
        for win in $(xdotool search --pid "$pid" 2>/dev/null); do
            read -r inst cls <<<"$(wm_class "$win")"
            [[ $cls =~ $TERMINALS && $inst != scratchpad ]] && { printf '0x%08X\n' "$win"; return; }
        done
    done
}

bspc subscribe node_add node_remove | while read -r event _ _ a b; do
    case $event in
    node_add)
        node=$b
        read -r inst cls <<<"$(wm_class "$node")"
        [[ $inst =~ $SWALLOW || $cls =~ $SWALLOW ]] || continue
        pid=$(wm_pid "$node"); [[ -n $pid ]] || continue
        term=$(terminal_for_pid "$pid"); [[ -n $term ]] || continue
        # Put the app where the terminal was, then hide the terminal.
        bspc node "$node" -s "$term" 2>/dev/null || true
        bspc node "$term" -g hidden=on
        echo "$term" > "$state/$node"
        ;;
    node_remove)
        node=$a
        [[ -f $state/$node ]] || continue
        term=$(<"$state/$node"); rm -f "$state/$node"
        bspc node "$term" -g hidden=off -f 2>/dev/null
        ;;
    esac
done
