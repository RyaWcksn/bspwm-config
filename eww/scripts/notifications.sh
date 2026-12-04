#!/bin/bash
# Recent dunst notifications (history) as JSON for the dashboard.
#
# dunst only keeps closed notifications in its history (timed out or dismissed).
# Timestamps are microseconds on the boot-time clock, the same clock as
# /proc/uptime (it keeps counting during suspend), so "time ago" stays correct.

limit=30
history=$(dunstctl history 2>/dev/null) || history='{"data":[[]]}'
now_us=$(awk '{printf "%d", $1 * 1000000}' /proc/uptime)

cache="${XDG_CACHE_HOME:-$HOME/.cache}/notif-icons"
mkdir -p "$cache"

# The app's own icon from the icon theme / .desktop files ("Google Chrome" ->
# google-chrome.png). SVGs are converted once to PNG. Prints nothing if none.
app_icon() {
    local app=$1 slug name f icon=""
    [[ -n $app ]] || return
    slug=$(tr 'A-Z ' 'a-z-' <<<"$app")
    local names=("$slug")
    # Icon= of a .desktop file whose Name= is the app name
    f=$(grep -lx "Name=$app" /usr/share/applications/*.desktop ~/.local/share/applications/*.desktop 2>/dev/null | head -n1)
    [[ -n $f ]] && names+=("$(sed -n 's/^Icon=//p' "$f" | head -n1)")
    for name in "${names[@]}"; do
        [[ -n $name ]] || continue
        if [[ $name == /* && -f $name ]]; then icon=$name; break; fi
        icon=$(find ~/.local/share/icons/hicolor /usr/share/icons/hicolor /usr/share/pixmaps \
                    /var/lib/flatpak/exports/share/icons/hicolor \
                    -iname "$name.png" -o -iname "$name.svg" 2>/dev/null | sort -V | tail -n1)
        [[ -n $icon ]] && break
    done
    if [[ $icon == *.svg ]]; then
        local png="$cache/app-$slug.png"
        [[ -f $png ]] || magick -background none "$icon" -resize 96x96 "$png" 2>/dev/null
        [[ -f $png ]] && icon=$png || icon=""
    fi
    printf '%s' "$icon"
}

# Pick an icon per notification: cached copy (cache-icon.sh) -> the original
# file if it still exists -> the app's theme icon -> none (the panel shows a
# letter badge instead).
declare -A by_app      # one theme-icon lookup per app name
icon_list=""
while IFS=$'\x1f' read -r id path app; do   # \x1f: tabs would merge empty fields
    if   [[ -f $cache/$id.png ]]; then icon=$cache/$id.png
    elif [[ -n $path && -f $path ]]; then icon=$path
    else
        key="_$app"    # prefix: an empty app name is not a valid array key
        [[ -n ${by_app[$key]+set} ]] || by_app[$key]=$(app_icon "$app")
        icon=${by_app[$key]}
    fi
    icon_list+="$id"$'\t'"$icon"$'\n'
done < <(jq -r '.data[0][] | [(.id.data|tostring), (.icon_path.data // ""), (.appname.data // "")] | join("\u001f")' <<<"$history")
icons=$(printf '%s' "$icon_list" | jq -R 'split("\t") | {key: .[0], value: (.[1] // "")}' | jq -s 'from_entries')

jq -c --argjson now "$now_us" --argjson icons "$icons" --argjson limit "$limit" '
  def strip_tags: gsub("<[^>]+>"; "");
  def unescape:
    gsub("&lt;"; "<") | gsub("&gt;"; ">") | gsub("&quot;"; "\"")
    | gsub("&#39;|&apos;"; "'\''") | gsub("&amp;"; "&");
  def squash: gsub("\\s+"; " ") | sub("^ "; "") | sub(" $"; "");
  def cut($n): if length > $n then (.[0:$n - 1] | sub("\\s+$"; "")) + "…" else . end;
  def clean($n): strip_tags | unescape | squash | cut($n);
  def ago:
    (($now - .) / 1000000) as $s
    | if $s < 60 then "今"
      elif $s < 3600 then "\($s / 60 | floor)分前"
      elif $s < 86400 then "\($s / 3600 | floor)時間前"
      else "\($s / 86400 | floor)日前" end;

  .data[0]
  | sort_by(-.timestamp.data)
  | { count: length,
      items: (.[:$limit] | map(
        (.summary.data | clean(60)) as $summary
        # browsers put the site name on the first line ("app.slack.com"); drop it
        | (.body.data | strip_tags | sub("^\\s*[\\w.-]+\\.[a-z]{2,}\\s*\\n"; "") | clean(140)) as $body
        | { id: .id.data,
            app: ((.appname.data | clean(30)) | if . == "" then "通知" else . end),
            summary: $summary,
            body: (if $body == $summary then "" else $body end),
            ago: (.timestamp.data | ago),
            urgent: (.urgency.data == "CRITICAL"),
            icon: ($icons[.id.data | tostring] // ""),
            initial: (.appname.data | clean(30) | if . == "" then "通" else .[0:1] | ascii_upcase end) }
      )) }
' <<<"$history"
