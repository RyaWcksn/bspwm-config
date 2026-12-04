#!/bin/bash
# Symlink this repo into place. Anything already there is moved to <path>.pre-install.
# Safe to re-run: existing correct links are left alone.
#
#   ./install.sh            link everything + generate theme colors (luka)
#   ./install.sh <theme>    same, with another starting theme (miku, teto, ...)

set -e
repo=$(cd "$(dirname "$0")" && pwd)
cfg="${XDG_CONFIG_HOME:-$HOME/.config}"

link() {   # link <repo path> <target>
    local src="$repo/$1" dst=$2
    if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
        echo "ok      $dst"; return
    fi
    if [[ -e "$dst" || -L "$dst" ]]; then
        mv "$dst" "$dst.pre-install"
        echo "backup  $dst -> $dst.pre-install"
    fi
    mkdir -p "$(dirname "$dst")"
    ln -s "$src" "$dst"
    echo "linked  $dst -> $src"
}

for d in bspwm sxhkd polybar dunst rofi alacritty picom touchegg tmux eww; do
    link "$d" "$cfg/$d"
done
link libinput-gestures.conf "$cfg/libinput-gestures.conf"
link tmux/tmux.conf         "$HOME/.tmux.conf"
link x11/Xresources         "$HOME/.Xresources"

chmod +x "$repo"/bspwm/bspwmrc "$repo"/bspwm/scripts/*.sh "$repo"/polybar/*.sh

# color files are generated, not committed
"$repo/bspwm/scripts/theme.sh" write "${1:-luka}"
echo "theme   ${1:-luka} (switch any time with super + F6)"
