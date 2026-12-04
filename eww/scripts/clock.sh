#!/bin/bash
# Clock data for the dashboard as JSON: time, date and weekday in Japanese.
days=(日 月 火 水 木 金 土)
printf '{"hm":"%s","md":"%s","year":"%s","wd":"%s曜日","greet":"%s"}\n' \
    "$(date +%H:%M)" "$(date +%-m月%-d日)" "$(date +%Y年)" "${days[$(date +%w)]}" \
    "$(h=$(date +%-H); if ((h < 5)); then echo 夜更かし; elif ((h < 11)); then echo おはよう; elif ((h < 18)); then echo こんにちは; else echo こんばんは; fi)"
