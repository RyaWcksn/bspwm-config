#!/bin/bash
# Rofi picker for the default audio output / input (PipeWire via pactl).

theme="$HOME/.config/rofi/spotlight-audio.rasi"
icon="$HOME/.config/bspwm/assets/crop_fuyuko.jpg"

pick() {   # pick <sinks|sources> <label>
    local type=$1 label=$2 current names=() rows=() idx
    current=$(pactl "get-default-${type%s}")
    # skip ".monitor" sources: they're loopbacks of outputs, not microphones
    while IFS=$'\t' read -r name desc; do
        names+=("$name")
        if [[ "$name" == "$current" ]]; then rows+=("✓  $desc"); else rows+=("   $desc"); fi
    done < <(pactl -f json list "$type" \
             | jq -r '.[] | select(.name | endswith(".monitor") | not) | "\(.name)\t\(.description)"')

    (( ${#names[@]} )) || { dunstify -i "$icon" "Audio" "No $label devices found"; exit 1; }

    idx=$(printf '%s\n' "${rows[@]}" | rofi -dmenu -i -p "$label:" -format i -theme "$theme") || exit 0
    [[ -z "$idx" ]] && exit 0
    pactl "set-default-${type%s}" "${names[$idx]}" &&
        dunstify -r 9918 -i "$icon" "Audio" "$label: ${rows[$idx]:3}"
}

choice=$(printf 'Output (speakers / headphones)\nInput (microphone)\n' \
         | rofi -dmenu -i -p "Audio:" -format i -theme "$theme") || exit 0

case "$choice" in
    0) pick sinks "Output" ;;
    1) pick sources "Input" ;;
esac
