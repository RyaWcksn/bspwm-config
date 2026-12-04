#!/bin/bash
# Open a notification from the dashboard's history panel.
#
# Once a notification has closed, the app that sent it forgets it, so its
# "open the right tab / channel" action is gone (dunst then falls back to
# opening the link in a new tab). So:
#   - Slack (web, in Chrome): focus the Slack window and jump to the channel
#     or person with Slack's quick switcher (Ctrl+K).
#   - anything else: show the notification again (dunstctl history-pop).
#
# Usage: notif-open.sh <dunst notification id>

id=$1
n=$(dunstctl history | jq -c --argjson id "$id" '.data[0][] | select(.id.data == $id)')
[[ -n $n ]] || exit 1

summary=$(jq -r '.summary.data' <<<"$n")
urls=$(jq -r '.urls.data // ""' <<<"$n")

close_dashboard() { "$HOME/.config/eww/scripts/toggle.sh" close >/dev/null 2>&1; }

if [[ $urls == *app.slack.com* ]]; then
    # "New message in #general" / "New message in team-dev" /
    # "New message from Jane Doe" -> general / team-dev / Jane Doe
    target=$(sed -nE 's/^New message (in|from) #?(.+)$/\2/p' <<<"$summary")

    # Slack in a Chrome tab: the window title ends in "- Slack - Google Chrome"
    # while Slack is the active tab (or in its own app window: "... - Slack").
    win=$(xdotool search --name ' - Slack( - Google Chrome)?$' 2>/dev/null | head -n1)
    if [[ -z $win ]]; then
        notify-send -a Dashboard "Slack が見つかりません" \
            "Slack isn't the active tab in any Chrome window. Open it in its own window (Chrome: ⋮ → Cast, save and share → Install page as app) so it can always be found."
        exit 1
    fi

    close_dashboard
    # bspc focus also switches to the window's desktop
    bspc node "$(printf '0x%08X' "$win")" -f 2>/dev/null || xdotool windowactivate --sync "$win"
    if [[ -n $target ]]; then
        sleep 0.15
        xdotool key --clearmodifiers ctrl+k
        sleep 0.35
        xdotool type --delay 12 -- "$target"
        sleep 0.6              # let the switcher find it
        xdotool key Return
    fi
else
    dunstctl history-pop "$id"
fi
