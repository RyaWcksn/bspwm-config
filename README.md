# bspwm-config

My bspwm desktop on Arch Linux: bspwm + sxhkd + polybar + dunst + rofi + alacritty + tmux,
with switchable Vocaloid-inspired colorschemes, multi-monitor hotplug and rofi menus for
Wi-Fi, Bluetooth, audio and power.

![desktop](screenshots/desktop.png)

## Features

- **7 switchable colorschemes** (base16): `luka`, `miku`, `rin_len`, `kaito`, `gumi`, `ia`, `teto`.
  One switch recolors window borders, polybar, dunst, every rofi menu, alacritty and tmux live.
- **Multi-monitor**: plug a monitor in and it is enabled automatically (saved layout);
  desktops 一–五 stay on the laptop, 六–十 go to the external screen. Extend / mirror /
  external-only / laptop-only from a menu.
- **Rofi menus** for Wi-Fi (adapter picker, hidden networks, saved-password updates),
  Bluetooth, audio output/input, power profile, monitor layout and theme.
- **Low battery alert** below 15% (critical dunst notification + sound), polls sysfs once a minute.
- **Screenshots** to `~/Pictures/Screenshots` + clipboard; blurred-wallpaper lock screen
  with `xss-lock` (locks before suspend / screen off).
- Touchpad gestures: 4-finger swipe switches desktops, 3-finger swipe = back/forward,
  pinch to zoom.

## Install

```sh
git clone https://github.com/RyaWcksn/bspwm-config.git ~/bspwm-config
cd ~/bspwm-config
./install.sh          # or ./install.sh miku   to start with another theme
```

`install.sh` symlinks each folder into `~/.config` (plus `~/.tmux.conf`, `~/.Xresources`),
moves anything already there to `<name>.pre-install`, and generates the theme color files.
It is safe to re-run.

### Packages (like `brew bundle`)

[`packages/`](packages) holds this machine's explicitly installed packages
(`pacman.txt` for the official repos, `aur.txt` for the AUR):

```sh
packages/pkg.sh install   # install everything on a fresh system (needs yay for the AUR list)
packages/pkg.sh dump      # refresh the lists after installing/removing things
packages/pkg.sh diff      # what's installed but not listed, and vice versa
```

### Dependencies (Arch package names)

| Purpose | Packages |
|---|---|
| Core | `bspwm` `sxhkd` `polybar` `dunst` `rofi` `alacritty` `tmux` `feh` |
| Menus & system | `networkmanager` `bluez-utils` `pipewire-pulse` `jq` `brightnessctl` `playerctl` `tuned` `tuned-ppd` |
| Screenshots & lock | `scrot` `xclip` `sxiv` `i3lock` `xss-lock` `imagemagick` `xorg-xdpyinfo` |
| Music & sounds | `mpd` `mpc` `mpv` |
| Input | `libinput-gestures` (AUR) `touchegg` `xdotool` `xorg-xinput` |
| Fonts | `noto-fonts-cjk` `ttf-jetbrains-mono` Montserrat |

## Keybindings

| Key | Action |
|---|---|
| `super + Return` | Terminal (alacritty) |
| `super + space` / `super + F4` | App launcher (spotlight / launchpad) |
| `super + q` / `super + shift + q` | Close / kill window |
| `super + h j k l` | Focus window |
| `super + shift + h j k l` | Swap window (moves to next monitor at the edge) |
| `super + alt + h j k l` / `+ shift` | Grow / shrink window |
| `super + ctrl + h j k l` | Move floating window |
| `super + ctrl + 1–9` / `super + ctrl + space` | Preselect split ratio / cancel |
| `super + v` / `super + shift + v` | Rotate split |
| `super + t` / `s` / `f` | Tiled / floating / fullscreen |
| `super + 1–0` | Go to desktop 一–十 (any monitor) |
| `super + shift + 1–0` | Send window to desktop |
| `super + [` / `]` | Focus previous / next monitor |
| `super + shift + [` / `]` | Send window to previous / next monitor |
| `super + ctrl + [` / `]` | Send desktop to previous / next monitor |
| `super + F1` | Wi-Fi menu |
| `super + F2` | Bluetooth menu |
| `super + F3` | Audio output / input |
| `super + F5` | Power profile |
| `super + F6` / `super + shift + F6` | Pick theme / next theme |
| `super + F7` | Monitor layout |
| `super + shift + x` | Lock screen |
| `super + shift + s` | Suspend |
| `super + n` / `super + shift + n` | Close notification / close all |
| `super + ctrl + n` / `super + ctrl + shift + h` | Notification actions / history |
| `Print` / `alt + Print` / `ctrl + Print` | Screenshot screen / area / window |
| `super + shift + t` | Toggle polybar |
| `super + alt + r` / `super + alt + q` | Restart / quit bspwm |

## Themes

Each theme is a base16 palette in [`bspwm/themes/`](bspwm/themes). To add one, drop in
another `<name>.theme` with `base00`–`base0F` (optional `accent` / `accent_fg` overrides)
and it shows up in the `super + F6` menu.

```sh
~/.config/bspwm/scripts/theme.sh teto     # switch
~/.config/bspwm/scripts/theme.sh next     # cycle
```

The per-app color files (`polybar/colors.ini`, `rofi/colors.rasi`, `alacritty/colors.toml`,
`tmux/colors.conf`, `dunst/dunstrc.d/99-theme.conf`) are generated and git-ignored.

## Layout

```
bspwm/        bspwmrc, scripts/ (menus, theme, display, battery, lock…), themes/, assets/
sxhkd/        keybindings
polybar/      bar config + launch.sh (one bar per monitor)
dunst/        notifications
rofi/         menu themes
alacritty/    terminal
tmux/         tmux.conf
picom/        compositor (disabled by default to save battery)
touchegg/     pinch gestures
libinput-gestures.conf
x11/          Xresources (DPI)
```
