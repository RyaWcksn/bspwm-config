#!/bin/bash
# screenshot.sh [all|area|window]
# Saves to ~/Pictures/Screenshots, copies to clipboard, notifies, then opens a preview.

dir="$HOME/Pictures/Screenshots"
mkdir -p "$dir"
# seconds in the name so quick shots don't overwrite each other
file="$dir/Screenshot_$(date +%Y-%m-%d_%H.%M.%S).png"

case "${1:-all}" in
    all)    args=() ;;
    area)   args=(-s --freeze) ;;
    window) args=(-u) ;;
    *)      echo "usage: $0 [all|area|window]" >&2; exit 1 ;;
esac

scrot "${args[@]}" "$file" || exit 0      # Esc during area selection
[[ -f "$file" ]] || exit 0

xclip -selection clipboard -target image/png -i "$file"
dunstify -i "$file" "Screenshot saved" "$(basename "$file")\nCopied to clipboard" -t 5000
sxiv -b "$file" &
