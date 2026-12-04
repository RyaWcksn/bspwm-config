#!/bin/bash
# 電源 power menu: a manga page of five panels (super + shift + Escape).
#
#   powermenu.sh            show / hide
#   powermenu.sh close      hide (click on the empty page)
#   powermenu.sh <action>   lock | suspend | logout | reboot | poweroff
#
# Log out, restart and power off need a second click on the same panel.
# In 省電力 mode (eww off) the same menu comes up in rofi.

run="${XDG_RUNTIME_DIR:-/tmp}"
TOGGLE="$HOME/.config/eww/scripts/toggle.sh"
assets="$HOME/.config/bspwm/assets"
thumbs="${XDG_CACHE_HOME:-$HOME/.cache}/eww-power"

# panel images (one per action), from bspwm/assets
declare -A img=([lock]=saihate_3.jpg [suspend]=sakuya_2.jpg [logout]=fuyuko2.jpg
                [reboot]=hatsune_miku.jpg [poweroff]=sakuya_8.jpg)

light() { [[ $(cat "$HOME/.config/bspwm/session.mode" 2>/dev/null) == light ]]; }
alive() { pgrep -x eww >/dev/null && timeout 1 eww ping >/dev/null 2>&1; }
e() { timeout 2 eww "$@"; }
is_open() { e active-windows 2>/dev/null | grep -q '^powermenu:'; }

# Small copies of the images (the originals are wallpapers; GTK would scale
# them on every draw). Made once; remade when an image changes.
make_thumbs() {
    mkdir -p "$thumbs"
    local a
    for a in "${!img[@]}"; do
        local src="$assets/${img[$a]}" dst="$thumbs/$a.jpg"
        # remake when the picture or the choice of picture changed
        if [[ ! -f $dst || $src -nt $dst || $(cat "$thumbs/$a.src" 2>/dev/null) != "${img[$a]}" ]]; then
            magick "$src" -resize 'x1000>' -quality 88 "$dst" 2>/dev/null && echo "${img[$a]}" > "$thumbs/$a.src"
        fi
    done
}

do_action() {
    case $1 in
        lock)     loginctl lock-session ;;      # xss-lock runs lock.sh
        suspend)  systemctl suspend ;;          # xss-lock locks first
        logout)   bspc quit ;;
        reboot)   systemctl reboot ;;
        poweroff) systemctl poweroff ;;
    esac
}

rofi_menu() {
    local c
    c=$(printf '%s\n' "ロック — lock" "スリープ — suspend" "ログアウト — log out" "再起動 — restart" "電源オフ — power off" |
        rofi -dmenu -i -p "電源:" -theme "$HOME/.config/rofi/spotlight.rasi") || exit 0
    local a
    case $c in ロック*) a=lock ;; スリープ*) a=suspend ;; ログアウト*) a=logout ;; 再起動*) a=reboot ;; 電源オフ*) a=poweroff ;; *) exit 0 ;; esac
    if [[ $a == logout || $a == reboot || $a == poweroff ]]; then
        [[ $(printf 'いいえ — no\nはい — yes\n' | rofi -dmenu -p "本当に? ($c)" -theme "$HOME/.config/rofi/spotlight.rasi") == はい* ]] || exit 0
    fi
    do_action "$a"
}

close() { alive && { e close powermenu >/dev/null 2>&1; e update pm_confirm=""; }; }

case ${1:-toggle} in
    toggle)
        if light; then rofi_menu; exit; fi
        if alive && is_open; then close; exit; fi
        make_thumbs
        alive || "$TOGGLE" daemon || exit 1
        e update pm_confirm="" pm_dir="$thumbs"
        e open powermenu --screen "$(bspc query -M -m focused --names)" >/dev/null 2>&1 ;;
    close) close ;;
    lock|suspend)
        close; sleep 0.2; do_action "$1" ;;
    logout|reboot|poweroff)
        if [[ $(e get pm_confirm) != "$1" ]]; then
            e update pm_confirm="$1"            # first click: ask to click again
        else
            close; sleep 0.2; do_action "$1"
        fi ;;
    *) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
