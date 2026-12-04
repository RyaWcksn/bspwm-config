#!/bin/bash
# dunst runs this for every notification (rule [cache_icons] in dunstrc).
# Apps like Chrome pass their icon as a temp file that is deleted soon after,
# so keep a small copy per notification id for the eww dashboard's history panel.
# Copies older than 7 days are removed.

dir="${XDG_CACHE_HOME:-$HOME/.cache}/notif-icons"
mkdir -p "$dir"

src=$DUNST_ICON_PATH
[[ -n $src && -f $src && -n $DUNST_ID ]] || exit 0

magick "$src" -resize 96x96 "$dir/$DUNST_ID.png" 2>/dev/null || cp -f "$src" "$dir/$DUNST_ID.png"

find "$dir" -type f -mtime +7 -delete 2>/dev/null
exit 0
