#!/bin/bash
# Screen recording with ffmpeg (no extra apps): video + system sound + mic.
#
#   record.sh          start (rofi menu) or, while recording, stop   (shift + Print)
#   record.sh full     record the focused monitor
#   record.sh area     drag to select an area (Esc cancels)
#   record.sh window   record the focused window
#   record.sh stop     stop and save
#
# Audio is picked in a second menu (system + mic / system / mic / none);
# the last choice is remembered. Override: RECORD_AUDIO=system record.sh full
# Saves MP4s to ~/Videos/Recordings. Uses the Intel GPU encoder (VAAPI), so
# recording barely touches the CPU; falls back to x264 without it.
# Notifications are paused while recording, so they don't end up in the video.

dir="$HOME/Videos/Recordings"
run="${XDG_RUNTIME_DIR:-/tmp}"
pidf="$run/record.pid" filef="$run/record.file" logf="$run/record.log"
audiof="$HOME/.config/bspwm/record.audio"
THEME="$HOME/.config/rofi/spotlight.rasi"
GPU=/dev/dri/renderD128

notify() { dunstify -r 9930 -a Recorder "$@"; }
bar() { polybar-msg action rec hook 0 >/dev/null 2>&1; }
recording() { [[ -f $pidf ]] && kill -0 "$(cat "$pidf")" 2>/dev/null; }
audio_mode() { echo "${RECORD_AUDIO:-$(cat "$audiof" 2>/dev/null || echo both)}"; }

start() {
    local target=$1 grab=() vf ain=() amap=() mode
    mkdir -p "$dir"
    local file="$dir/Recording_$(date +%Y-%m-%d_%H.%M.%S)"

    case $target in
        full)   # focused monitor
            read -r x y w h < <(bspc query -T -m focused | jq -r '.rectangle | "\(.x) \(.y) \(.width) \(.height)"')
            grab=(-video_size "${w}x${h}" -i "$DISPLAY+$x,$y") ;;
        window)
            local wid; wid=$(xdotool getactivewindow 2>/dev/null) || { notify "Recorder" "No focused window"; exit 1; }
            eval "$(xdotool getwindowgeometry --shell "$wid")"      # X Y WIDTH HEIGHT
            grab=(-video_size "${WIDTH}x${HEIGHT}" -i "$DISPLAY+$X,$Y") ;;
        area)
            grab=(-select_region 1 -i "$DISPLAY") ;;
        *) exit 1 ;;
    esac

    # H.264 needs even width/height
    vf='crop=trunc(iw/2)*2:trunc(ih/2)*2'
    local venc
    if [[ -e $GPU ]]; then
        venc=(-c:v h264_vaapi -qp 24); vf+=',format=nv12,hwupload'
    else
        venc=(-c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p)
    fi

    local sysmon; sysmon="$(pactl get-default-sink).monitor"
    mode=$(audio_mode)
    case $mode in
        both)   ain=(-f pulse -i "$sysmon" -f pulse -i default)
                amap=(-filter_complex "[0:v]$vf[v];[1:a][2:a]amix=inputs=2:duration=first:normalize=0[a]" -map '[v]' -map '[a]') ;;
        system) ain=(-f pulse -i "$sysmon"); amap=(-filter_complex "[0:v]$vf[v]" -map '[v]' -map 1:a) ;;
        mic)    ain=(-f pulse -i default);   amap=(-filter_complex "[0:v]$vf[v]" -map '[v]' -map 1:a) ;;
        none)   amap=(-filter_complex "[0:v]$vf[v]" -map '[v]') ;;
    esac
    local aenc=(); [[ $mode != none ]] && aenc=(-c:a aac -b:a 160k)
    local hw=(); [[ -e $GPU ]] && hw=(-vaapi_device "$GPU")

    # Record to .mkv (survives a crash), turned into .mp4 when stopped.
    # Pause notifications, remembering whether 通知停止 (DND) was already on.
    dunstctl is-paused > "$run/record.dnd"
    dunstctl set-paused true
    date +%s > "$run/record.start"
    setsid ffmpeg -nostdin -hide_banner -loglevel error -y "${hw[@]}" \
        -f x11grab -framerate 30 -draw_mouse 1 "${grab[@]}" \
        "${ain[@]}" "${amap[@]}" "${venc[@]}" "${aenc[@]}" \
        "$file.mkv" 2>"$logf" &
    echo $! > "$pidf"; echo "$file" > "$filef"
    bar

    # area: ffmpeg waits for the selection; Esc makes it exit
    sleep 1
    if ! recording; then
        restore_dnd
        rm -f "$pidf" "$file.mkv"; bar
        [[ $target == area ]] && exit 0                      # selection cancelled
        notify -u critical "Recording failed" "$(tail -n3 "$logf")"; exit 1
    fi
    "$HOME/.config/eww/scripts/popup.sh" rec on     # ● 録画 timer (eww); the bar shows it too
}

restore_dnd() {
    [[ $(cat "$run/record.dnd" 2>/dev/null) == true ]] || dunstctl set-paused false
    rm -f "$run/record.dnd"
}

stop() {
    recording || { rm -f "$pidf"; bar; return; }
    local pid file; pid=$(cat "$pidf"); file=$(cat "$filef")
    kill -INT "$pid"                                       # lets ffmpeg finish the file
    for _ in $(seq 50); do kill -0 "$pid" 2>/dev/null || break; sleep 0.1; done
    kill -0 "$pid" 2>/dev/null && kill -KILL "$pid"
    rm -f "$pidf" "$filef" "$run/record.start"; bar
    "$HOME/.config/eww/scripts/popup.sh" rec off
    restore_dnd

    # mkv -> mp4 (no re-encode, a second or two); keep the mkv if that fails
    if ffmpeg -nostdin -hide_banner -loglevel error -y -i "$file.mkv" -c copy -movflags +faststart "$file.mp4"; then
        rm -f "$file.mkv"; file+=.mp4
    else
        file+=.mkv
    fi
    local len; len=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$file" | cut -d. -f1)
    action=$(notify -A open,Play -A folder,"Show folder" "Recording saved" \
             "$(basename "$file") · $((len / 60))m $((len % 60))s · $(du -h "$file" | cut -f1)" -t 8000)
    case $action in
        open)   setsid -f xdg-open "$file" >/dev/null 2>&1 ;;
        folder) setsid -f xdg-open "$dir" >/dev/null 2>&1 ;;
    esac
}

menu() {
    # 1) what to record
    local target choice
    choice=$(printf '%s\n' "画面 — full screen" "範囲 — select area" "窓 — focused window" |
             rofi -dmenu -i -p "Record:" -theme "$THEME" \
                  -mesg "Stop with shift + Print or by clicking ● 録画 on the bar") || exit 0
    case $choice in
        画面*) target=full ;; 範囲*) target=area ;; 窓*) target=window ;; *) exit 0 ;;
    esac

    # 2) which sound; the last choice is marked ● and preselected
    local last; last=$(audio_mode)
    local -a modes=(both system mic none)
    local -A label=([both]="音+声 — system sound + mic" [system]="音 — system sound only"
                    [mic]="声 — mic only" [none]="無音 — no audio")
    local m sel=0 i=0 lines=()
    for m in "${modes[@]}"; do
        lines+=("${label[$m]}$([[ $m == "$last" ]] && echo "  ●")")
        [[ $m == "$last" ]] && sel=$i; i=$((i + 1))
    done
    choice=$(printf '%s\n' "${lines[@]}" |
             rofi -dmenu -i -p "Audio:" -selected-row "$sel" -theme "$THEME") || exit 0
    for m in "${modes[@]}"; do
        [[ $choice == "${label[$m]}"* ]] && { echo "$m" > "$audiof"; break; }
    done

    start "$target"
}

case ${1:-toggle} in
    toggle) if recording; then stop; else menu; fi ;;
    full|area|window) recording && stop || start "$1" ;;
    stop)   stop ;;
    status) recording && echo recording || echo idle ;;
    *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
