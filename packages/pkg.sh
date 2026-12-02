#!/bin/bash
# Package list for this machine, like `brew bundle` on macOS.
#
#   pkg.sh dump      save explicitly installed packages to pacman.txt / aur.txt
#   pkg.sh install   install everything in the lists (skips what's already installed)
#   pkg.sh diff      compare the lists with what's installed now
#
# Only *explicitly* installed packages are listed; dependencies come back automatically.

set -e
dir=$(cd "$(dirname "$0")" && pwd)
native="$dir/pacman.txt"
aur="$dir/aur.txt"

current_native() { pacman -Qqen | sort; }
current_aur()    { pacman -Qqem | grep -v -- '-debug$' | sort; }

case "${1:-}" in
    dump)
        current_native > "$native"
        current_aur    > "$aur"
        echo "saved $(wc -l < "$native") official packages -> $native"
        echo "saved $(wc -l < "$aur") AUR packages      -> $aur"
        ;;
    install)
        # packages that were renamed/removed from the repos would make pacman abort, so filter them
        mapfile -t avail < <(comm -12 <(sort "$native") <(pacman -Slq | sort -u))
        missing=$(comm -23 <(sort "$native") <(printf '%s\n' "${avail[@]}"))
        [[ -n "$missing" ]] && echo "not in the repos anymore (skipped): $(echo $missing)"
        sudo pacman -S --needed "${avail[@]}"
        if [[ -s "$aur" ]]; then
            if command -v yay >/dev/null; then
                yay -S --needed - < "$aur"
            elif command -v paru >/dev/null; then
                paru -S --needed - < "$aur"
            else
                echo "No AUR helper found. Install yay first, then: yay -S --needed - < $aur"
            fi
        fi
        ;;
    diff)
        echo "== installed but not in the lists (run 'pkg.sh dump' to add):"
        comm -13 <(sort "$native" "$aur") <(sort <(current_native) <(current_aur)) | sed 's/^/  + /'
        echo "== in the lists but not installed (run 'pkg.sh install', or remove from the list):"
        comm -23 <(sort "$native" "$aur") <(sort <(current_native) <(current_aur)) | sed 's/^/  - /'
        ;;
    *)
        sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
        ;;
esac
