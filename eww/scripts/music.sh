#!/bin/bash
# Now-playing info from mpd as JSON, printed again every time the song or
# play state changes. Cover art is read from the file's embedded picture
# (or cover.jpg in its folder) and cached in $XDG_RUNTIME_DIR.

cover="${XDG_RUNTIME_DIR:-/tmp}/eww-cover"
fallback="$HOME/.config/bspwm/assets/space.jpg"
music_dir=$(sed -n 's/^music_directory[[:space:]]*"\(.*\)"/\1/p' ~/.config/mpd/mpd.conf 2>/dev/null)
music_dir=${music_dir/#\~/$HOME}; music_dir=${music_dir:-$HOME/Music}

# repeat / random / single as JSON fields, e.g. "repeat":"on","random":"off","single":"off"
modes() {
    mpc status '"repeat":"%repeat%","random":"%random%","single":"%single%"' 2>/dev/null \
        || printf '"repeat":"off","random":"off","single":"off"'
}

json_escape() { jq -Rs 'rtrimstr("\n")'; }

first=1        # no now-playing popup for the very first emit (daemon start)
emit() {
    local file status title artist album img changed=0
    file=$(mpc current -f '%file%' 2>/dev/null)
    if [[ -z $file ]]; then
        printf '{"status":"stopped","title":"","artist":"","album":"","cover":"%s",%s}\n' "$fallback" "$(modes)"
        return
    fi
    status=$(mpc status '%state%' 2>/dev/null)
    title=$(mpc current -f '[%title%]|[%file%]' | json_escape)
    artist=$(mpc current -f '%artist%' | json_escape)
    album=$(mpc current -f '%album%' | json_escape)

    # Refresh cover only when the song changes.
    if [[ $file != "$(cat "$cover.src" 2>/dev/null)" ]]; then
        local src=""
        # 1) picture embedded in the file, 2) cover.* next to it (mpd albumart).
        # mpc prints status text when there is no picture, so check it's an image.
        for cmd in readpicture albumart; do
            mpc "$cmd" "$file" > "$cover.tmp" 2>/dev/null
            if magick identify "$cover.tmp" >/dev/null 2>&1; then src="$cover.tmp"; break; fi
        done
        # 3) any image in the album folder, its parent, or a Scans/Artwork folder,
        #    preferring names like cover / folder / front.
        if [[ -z $src ]]; then
            local dir="$music_dir/$(dirname "$file")"
            src=$(find "$dir" "$(dirname "$dir")" -maxdepth 2 -type f \
                    -iregex '.*\.\(jpe?g\|png\|webp\)' 2>/dev/null |
                  awk '{p = tolower($0) ~ /(cover|folder|front)[^\/]*$/ ? 0 : 1; print p "\t" $0}' |
                  sort -t$'\t' -k1,1n -k2,2 | head -n1 | cut -f2-)
        fi
        if [[ -n $src ]] && magick "$src" -resize 400x400^ -gravity center -extent 400x400 "$cover.png" 2>/dev/null; then
            :
        else
            cp "$fallback" "$cover.png"
        fi
        rm -f "$cover.tmp"
        echo "$file" > "$cover.src"
        changed=1
        # new file name each song so eww reloads the image
        rm -f "$cover"-*.png
        img="$cover-$(date +%s%N).png"; mv "$cover.png" "$img"; echo "$img" > "$cover.cur"
    fi
    img=$(cat "$cover.cur" 2>/dev/null || echo "$fallback")
    printf '{"status":"%s","title":%s,"artist":%s,"album":%s,"cover":"%s",%s}\n' \
        "$status" "$title" "$artist" "$album" "$img" "$(modes)"
    # new song while playing: now-playing card (popup.sh skips it while the dashboard is open)
    if (( changed && !first )) && [[ $status == playing ]]; then
        setsid -f "$HOME/.config/eww/scripts/popup.sh" song >/dev/null 2>&1
    fi
    first=0
}

emit
# player: song / play state changed; options: repeat / random / single changed
while mpc idle player options >/dev/null 2>&1; do emit; done
# mpd went away: keep showing "stopped" and retry
printf '{"status":"stopped","title":"","artist":"","album":"","cover":"%s","repeat":"off","random":"off","single":"off"}\n' "$fallback"
sleep 10; exec "$0"
