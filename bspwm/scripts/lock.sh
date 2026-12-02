#!/bin/bash
# Lock screen with a blurred wallpaper.
# The blurred image is generated once per resolution and cached, so locking is instant.

wallpaper="$HOME/.config/bspwm/assets/gazette.webp"
cache_dir="$HOME/.cache/lockscreen"

resolution=$(xdpyinfo | awk '/dimensions/{print $2}')   # e.g. 1920x1080
blurred="$cache_dir/blur-$resolution.png"

# (Re)build the cached image if missing or the wallpaper changed
if [[ ! -f "$blurred" || "$wallpaper" -nt "$blurred" ]]; then
    mkdir -p "$cache_dir"
    magick "$wallpaper" -resize "$resolution^" -gravity center -extent "$resolution" -blur 0x8 "$blurred"
fi

# i3lock forks once the screen is locked (needed for xss-lock --transfer-sleep-lock)
exec i3lock -e -i "$blurred"
