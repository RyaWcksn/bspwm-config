#!/bin/bash
# Rofi Wi-Fi menu (NetworkManager / nmcli).
#   - lists networks once each, strongest first, current one marked with ✓
#   - saved networks connect directly; new secured ones ask for a (hidden) password
#   - if a saved network's password changed, asks for the new one and updates it
#   - extra entries: rescan, hidden network, disconnect, turn Wi-Fi on/off
#   - with several adapters (e.g. a USB dongle) asks which one to use first
#
# usage: wifi.sh [--iface DEVICE] [--rescan]

THEME="$HOME/.config/rofi/spotlight-wifi.rasi"
PW_THEME="$HOME/.config/rofi/spotlight-password.rasi"
ICON="$HOME/.config/bspwm/assets/wifi.png"
NID=9917   # dunst id, so status updates replace each other

notify() { dunstify -r "$NID" -i "$ICON" "Wi-Fi" "$1" -t "${2:-4000}"; }
escape() { local t=${1//&/&amp;}; t=${t//</&lt;}; printf '%s' "${t//>/&gt;}"; }   # for pango -mesg
menu()   { rofi -dmenu -i -p "$1" -theme "$THEME" "${@:2}"; }

# Hidden networks don't broadcast their name, so ask for it, then the password
connect_hidden() {
    local ssid pw out args existed
    ssid=$(rofi -dmenu -p "SSID:" -theme "$PW_THEME" \
           -theme-str 'entry { placeholder: "Hidden network name"; }' </dev/null) || return
    [[ -z "$ssid" ]] && return
    pw=$(rofi -dmenu -password -p "Password:" -theme "$PW_THEME" \
         -theme-str 'entry { placeholder: "Password (leave empty if open)"; }' </dev/null) || return
    existed=$(nmcli -g NAME connection show | grep -Fx -- "$ssid")
    args=(device wifi connect "$ssid" ifname "$iface" hidden yes)
    [[ -n "$pw" ]] && args+=(password "$pw")
    notify "Connecting to hidden network $ssid…" 30000
    if out=$(nmcli --wait 30 "${args[@]}" 2>&1); then
        notify "Connected to $ssid"; unbind_active
    else
        # don't keep the broken profile this attempt created (wrong name/password)
        [[ -z "$existed" ]] && nmcli connection delete id "$ssid" >/dev/null 2>&1
        notify "Could not connect to $ssid\n${out##*Error: }" 8000
    fi
}

# Profiles made with "nmcli ... ifname X" only work on adapter X. Clear that so
# a saved network also works on another adapter (built-in card <-> USB dongle).
unbind() {   # unbind <profile>
    [[ -n "$(nmcli -g connection.interface-name connection show id "$1" 2>/dev/null)" ]] &&
        nmcli connection modify id "$1" connection.interface-name "" 2>/dev/null
}
unbind_active() { unbind "$(nmcli -g GENERAL.CONNECTION device show "$iface" 2>/dev/null)"; }

# --- Arguments ------------------------------------------------------------------
iface="" rescan=auto
while (( $# )); do
    case "$1" in
        --iface)  iface=$2; shift ;;
        --rescan) rescan=yes ;;
    esac
    shift
done

# --- Adapter --------------------------------------------------------------------
mapfile -t adapters < <(nmcli -t -f DEVICE,TYPE device | awk -F: '$2=="wifi"{print $1}')
(( ${#adapters[@]} )) || { notify "No Wi-Fi adapter found"; exit 1; }

pick_adapter() {
    local rows=() dev state conn product idx
    for dev in "${adapters[@]}"; do
        IFS=: read -r state conn < <(nmcli -t -f GENERAL.STATE,GENERAL.CONNECTION device show "$dev" \
                                     | cut -d: -f2- | paste -sd:)
        product=$(nmcli -g GENERAL.PRODUCT device show "$dev" | sed 's/ *[([].*//' | cut -c1-40 | sed 's/ *$//')
        state=${state#* (}; state=${state%)}
        rows+=("$dev   ${product:-unknown adapter}   ·   ${conn:-$state}")
    done
    idx=$(printf '%s\n' "${rows[@]}" | menu "Adapter:" -format i) || exit 0
    [[ -z "$idx" ]] && exit 0
    iface=${adapters[$idx]}
}

if [[ -n "$iface" ]] && ! printf '%s\n' "${adapters[@]}" | grep -qFx -- "$iface"; then
    iface=""   # adapter from --iface was unplugged
fi
if [[ -z "$iface" ]]; then
    if (( ${#adapters[@]} == 1 )); then iface=${adapters[0]}; else pick_adapter; fi
fi

# a freshly plugged dongle can show up as unmanaged; hand it to NetworkManager
if [[ "$(nmcli -g GENERAL.STATE device show "$iface")" == *unmanaged* ]]; then
    nmcli device set "$iface" managed yes && sleep 2
fi

# --- Wi-Fi radio off: only offer to turn it on -------------------------------
if [[ "$(nmcli radio wifi)" != "enabled" ]]; then
    choice=$(printf 'Turn Wi-Fi on\n' | menu "Wi-Fi is off:") || exit 0
    nmcli radio wifi on && notify "Wi-Fi turned on"
    exit 0
fi

# --- Build the network list ---------------------------------------------------
declare -A best_signal security
current=""
# terse output escapes ':' in SSIDs as '\:'; swap it out before splitting
while IFS= read -r line; do
    line=${line//\\:/$'\x01'}
    IFS=: read -r inuse signal sec ssid <<< "$line"
    ssid=${ssid//$'\x01'/:}
    [[ -z "$ssid" ]] && continue                     # hidden network
    [[ "$inuse" == "*" ]] && current=$ssid
    if [[ -z "${best_signal[$ssid]}" || "$signal" -gt "${best_signal[$ssid]}" ]]; then
        best_signal[$ssid]=$signal
        security[$ssid]=$sec
    fi
done < <(nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list ifname "$iface" --rescan "$rescan" 2>/dev/null)

# connected network first, then by signal strength
mapfile -t ssids < <(for s in "${!best_signal[@]}"; do
                         top=1; [[ "$s" == "$current" ]] && top=0
                         printf '%s\t%s\t%s\n' "$top" "${best_signal[$s]}" "$s"
                     done | sort -t$'\t' -k1,1n -k2,2nr | cut -f3-)

entries=()
for s in "${ssids[@]}"; do
    mark="   "; [[ "$s" == "$current" ]] && mark="✓  "
    open=""; [[ -z "${security[$s]}" || "${security[$s]}" == "--" ]] && open="  (open)"
    entries+=("$mark$s   ${best_signal[$s]}%$open")
done
extras=("↻  Rescan" "+  Hidden network…")
(( ${#adapters[@]} > 1 )) && extras+=("⇄  Change adapter")
[[ -n "$current" ]] && extras+=("✗  Disconnect from $current")
extras+=("Turn Wi-Fi off")

# -format i returns the row index, so SSIDs with odd characters map back exactly
idx=$(printf '%s\n' "${entries[@]}" "${extras[@]}" \
      | menu "Wi-Fi ($iface):" -format i ${current:+-mesg "Connected: $(escape "$current")"}) || exit 0
[[ -z "$idx" ]] && exit 0

if (( idx >= ${#entries[@]} )); then
    case "${extras[$(( idx - ${#entries[@]} ))]}" in
        *Rescan)          exec "$0" --iface "$iface" --rescan ;;
        *"Change adapter") exec "$0" ;;
        *Hidden*)         connect_hidden ;;
        *Disconnect*)     nmcli device disconnect "$iface" >/dev/null && notify "Disconnected from $current" ;;
        *"Wi-Fi off")     nmcli radio wifi off && notify "Wi-Fi turned off" ;;
    esac
    exit 0
fi

ssid=${ssids[$idx]}
sec=${security[$ssid]}
[[ "$ssid" == "$current" ]] && { notify "Already connected to $ssid"; exit 0; }

ask_password() {
    rofi -dmenu -password -p "Password for $ssid:" -theme "$PW_THEME" </dev/null
}

# Saved profile for this SSID? (profile names can differ from the SSID, so match the SSID itself)
profile=""
while IFS=: read -r name type; do
    [[ "$type" == "802-11-wireless" ]] || continue
    if [[ "$(nmcli -g 802-11-wireless.ssid connection show "$name" 2>/dev/null)" == "$ssid" ]]; then
        profile=$name; break
    fi
done < <(nmcli -t -f NAME,TYPE connection show)

notify "Connecting to $ssid…" 20000

if [[ -n "$profile" ]]; then
    unbind "$profile"
    if out=$(nmcli --wait 30 connection up id "$profile" ifname "$iface" 2>&1); then
        notify "Connected to $ssid"; exit 0
    fi
    # saved password probably changed: ask for a new one (secured networks only)
    if [[ -n "$sec" && "$sec" != "--" ]]; then
        pw=$(ask_password) || { notify "Cancelled"; exit 0; }
        [[ -z "$pw" ]] && { notify "Cancelled"; exit 0; }
        nmcli connection modify id "$profile" wifi-sec.psk "$pw"
        notify "Connecting to $ssid…" 20000
        if out=$(nmcli --wait 30 connection up id "$profile" ifname "$iface" 2>&1); then
            notify "Connected to $ssid"; exit 0
        fi
    fi
    notify "Could not connect to $ssid\n${out##*Error: }" 8000; exit 1
fi

# New network
args=(device wifi connect "$ssid" ifname "$iface")
if [[ -n "$sec" && "$sec" != "--" ]]; then
    pw=$(ask_password) || { notify "Cancelled"; exit 0; }
    [[ -z "$pw" ]] && { notify "Cancelled"; exit 0; }
    args+=(password "$pw")
fi
if out=$(nmcli --wait 30 "${args[@]}" 2>&1); then
    notify "Connected to $ssid"; unbind_active
else
    notify "Could not connect to $ssid\n${out##*Error: }" 8000; exit 1
fi
