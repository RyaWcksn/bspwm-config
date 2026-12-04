#!/bin/bash
# Weather for the dashboard's 天気 panel, as JSON. Data: wttr.in (no API key).
# Location comes from your IP address; to pin a city, put its name in
# ~/.config/eww/weather.location (e.g. "Jakarta").
# Cached for 30 minutes, so opening the dashboard doesn't hit the network each time.

cache="${XDG_CACHE_HOME:-$HOME/.cache}/eww-weather.json"
loc=$(head -n1 "$HOME/.config/eww/weather.location" 2>/dev/null)

if [[ -s $cache ]] && (( $(date +%s) - $(stat -c %Y "$cache") < 1800 )); then
    cat "$cache"; exit 0
fi

raw=$(curl -sf --max-time 8 "https://wttr.in/${loc// /+}?format=j1") || {
    # offline: last known weather, or a placeholder
    if [[ -s $cache ]]; then jq -c '.stale = true' "$cache"; else echo '{"ok":false}'; fi
    exit 0
}

jq -c '
  # wttr.in / WWO weather codes -> [kanji, Japanese description]
  def jp($c):
    ($c | tonumber) as $n
    | if   $n == 113 then ["晴", "晴れ"]
      elif $n == 116 then ["薄", "晴れ時々曇り"]
      elif $n == 119 or $n == 122 then ["曇", "曇り"]
      elif [143, 248, 260] | index($n) then ["霧", "霧"]
      elif [200, 386, 389, 392, 395] | index($n) then ["雷", "雷雨"]
      elif [179, 182, 185, 227, 230, 281, 284, 311, 314, 317, 320, 323, 326, 329, 332, 335, 338, 350, 362, 365, 368, 371, 374, 377] | index($n) then ["雪", "雪"]
      elif [176, 263, 266, 293, 296, 353] | index($n) then ["雨", "小雨"]
      elif [299, 302, 305, 308, 356, 359] | index($n) then ["雨", "大雨"]
      else ["曇", "曇り"] end;
  def wd($d): ["日","月","火","水","木","金","土"][($d + "T12:00:00Z" | fromdateiso8601 | strftime("%w") | tonumber)];
  .current_condition[0] as $c
  | jp($c.weatherCode) as $now
  | {
      ok: true, stale: false,
      place: .nearest_area[0].areaName[0].value,
      glyph: $now[0], desc: $now[1],
      temp: $c.temp_C, feels: $c.FeelsLikeC, hum: $c.humidity,
      rain: ([.weather[0].hourly[].chanceofrain | tonumber] | max),
      updated: ($c.observation_time // ""),
      days: [ .weather[] | jp(.hourly[4].weatherCode) as $j
              | {wd: wd(.date), glyph: $j[0], hi: .maxtempC, lo: .mintempC,
                 rain: ([.hourly[].chanceofrain | tonumber] | max)} ]
    }' <<<"$raw" > "$cache.tmp" && mv "$cache.tmp" "$cache"

cat "$cache" 2>/dev/null || echo '{"ok":false}'
