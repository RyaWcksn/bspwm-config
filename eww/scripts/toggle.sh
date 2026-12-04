#!/bin/bash
# Show / hide the dashboard on the focused monitor.
#   toggle.sh         toggle (super + d)
#   toggle.sh close   close it (click on the backdrop)
#   toggle.sh force   close no matter what: kills eww (super + alt + d)
#   toggle.sh daemon  just make sure one daemon runs (for the popups; not in 省電力)
#
# dash_open switches the dashboard's polls on and off, so it costs nothing while hidden.
#
# Careful with eww's client: most commands (active-windows, update, ...) silently
# start a second daemon when none answers, so every call checks `ping` first
# (ping never starts one), and every call has a time limit.

# eww must never inherit the lock fd (9>&-), or a daemon started from here
# would hold the lock forever.
e() { timeout 2 eww "$@" 9>&-; }

alive() { pgrep -x eww >/dev/null && timeout 1 eww ping >/dev/null 2>&1 9>&-; }

is_open() { alive && e active-windows 2>/dev/null | grep -q '^dashboard'; }

# More than one daemon = stacked dashboards that the client can't all reach.
dupes() { (( $(pgrep -xc eww) > 1 )); }

# Kill every eww process and the helper scripts it started (music.sh waits in
# `mpc idle` and would otherwise outlive it). Escalates to SIGKILL for a frozen eww.
kill_eww() {
    timeout 1 eww kill >/dev/null 2>&1 9>&-
    pkill -x eww
    for _ in 1 2 3 4 5; do pgrep -x eww >/dev/null || break; sleep 0.2; done
    pkill -KILL -x eww
    local p
    for p in $(pgrep -f 'scripts/[m]usic\.sh'); do pkill -P "$p"; kill "$p"; done 2>/dev/null
    return 0
}

# Start one daemon if none answers, and wait until it does (up to 4 s).
ensure_daemon() {
    alive && return 0
    kill_eww                                   # clear out any half-dead leftovers
    setsid -f eww daemon >/dev/null 2>&1 9>&-
    for _ in $(seq 40); do
        if timeout 1 eww ping >/dev/null 2>&1 9>&-; then
            dupes && { kill_eww; return 1; }   # someone else started one at the same time
            return 0
        fi
        sleep 0.1
    done
    return 1
}

close() {
    if dupes || ! alive; then kill_eww; return; fi   # duplicates / not answering: kill all
    e close dashboard >/dev/null 2>&1
    if is_open || ! alive; then
        kill_eww                               # still showing or stopped answering
    else
        e update dash_open=false >/dev/null 2>&1
    fi
}

open() {
    if [[ $(cat "$HOME/.config/bspwm/session.mode" 2>/dev/null) == light ]]; then
        dunstify -r 9920 "Dashboard" "省電力モード中 — switch to 通常 with super + F9 to use the dashboard" -t 4000
        return 1
    fi
    # Right after a cold start, eww's client sometimes misses the new daemon and
    # silently starts a second one (two stacked dashboards). So check for that
    # after opening, and if it happened, kill everything and try again.
    local try
    for try in 1 2 3; do
        ensure_daemon || { kill_eww; continue; }
        e update dash_open=true >/dev/null 2>&1
        e open dashboard --screen "$(bspc query -M -m focused --names)" >/dev/null 2>&1 || { kill_eww; continue; }
        # wait until it's really listed, so a quick second press closes it
        for _ in $(seq 10); do is_open && break; sleep 0.1; done
        sleep 0.3                              # give a stray second daemon time to show up
        dupes || return 0
        kill_eww
    done
    return 1
}

# force always works, so it skips the lock
[[ ${1:-} == force ]] && { kill_eww; exit 0; }

exec 9>"${XDG_RUNTIME_DIR:-/tmp}/eww-dashboard.lock"
flock -w 3 9 || exit 1          # a second press waits for the first to finish

case ${1:-toggle} in
    close)  close ;;
    # duplicates: one press closes everything; the next opens a single clean one
    toggle) if dupes || is_open; then close; else open; fi ;;
    daemon) [[ $(cat "$HOME/.config/bspwm/session.mode" 2>/dev/null) == light ]] && exit 1
            dupes && kill_eww
            ensure_daemon || ensure_daemon ;;
esac
