# bspwm-config

My bspwm desktop on Arch Linux: bspwm + sxhkd + polybar + picom + eww + dunst + rofi +
alacritty + tmux, with switchable Vocaloid-inspired colorschemes, a manga-page dashboard,
multi-monitor hotplug and rofi menus for Wi-Fi, Bluetooth, audio and power.

![desktop](screenshots/desktop.png)

| 漫画 dashboard (`super + d`) | 電源 power menu (`super + shift + Escape`) |
|---|---|
| ![dashboard](screenshots/dashboard.png) | ![power menu](screenshots/powermenu.png) |

![popups: recording indicator, now playing, volume OSD](screenshots/popups.png)
![bar](screenshots/bar.png)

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
- **eww 漫画 dashboard** (`super + d`): clock, weather (天気, wttr.in), calendar, quick
  toggles (Wi-Fi / Bluetooth / WARP / night light / do-not-disturb / power saving), music
  with cover art and repeat / shuffle / repeat-one, battery with a live watt graph,
  CPU / RAM / disk, and the dunst notification history with app icons (click a Slack
  notification to jump to its channel). Polls only run while it is open.
- **eww popups**: volume / brightness OSD, now-playing card on song change, ● 録画
  recording indicator with a timer, and a five-panel 電源 power menu (log out / restart /
  power off need a second click).
- **Screen recording** (`shift + Print`) with plain ffmpeg: full screen / area / window,
  with system sound + mic, system only, mic only or no audio. Uses the Intel GPU encoder
  (VAAPI); notifications are paused while recording. Saves MP4s to `~/Videos/Recordings`.
- **Session modes** (`super + F9`): 通常 normal, or 省電力 very light — stops picom, eww,
  gestures and other extras, turns Bluetooth off, disconnects WARP, stops Docker
  containers, dims to 40% and sets the CPU to power-saver. Normal mode restores it all.
- **picom** (v13): animations, rounded corners, dimmed inactive windows and a manga
  screentone shader on the translucent bar and dashboard.
- **Workflow**: drop-down terminal (`super + shift + Return`), window swallowing for
  mpv / sxiv / zathura, minimise / restore, clipboard history (`super + c`).
- Touchpad gestures: 3-finger swipe left / right switches desktops, pinch to zoom.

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
| Compositor & widgets | `picom` `eww` `curl` |
| Recording | `ffmpeg` `intel-media-driver` (VAAPI) |
| Optional extras | `clipmenu` `gammastep` `unclutter` |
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
| `super + ctrl + h j k l` | Preselect where the next window opens |
| `super + alt + ctrl + h j k l` | Nudge floating window |
| `super + ctrl + 1–9` / `super + ctrl + space` | Preselect split ratio / cancel |
| `super + v` / `super + shift + v` | Rotate split |
| `super + t` / `s` / `f` | Tiled / floating / fullscreen (`s` and `f` toggle back) |
| `super + m` / `super + b` | Monocle layout / equal sizes |
| `super + minus` / `super + shift + minus` | Minimise / restore window |
| `super + shift + Return` | Drop-down terminal |
| `super + d` / `super + alt + d` | Dashboard / force-close it |
| `super + c` | Clipboard history |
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
| `super + F9` | Session mode (通常 normal / 省電力 very light) |
| `super + shift + Escape` | Power menu |
| `super + shift + x` | Lock screen |
| `super + alt + s` | Suspend |
| `super + n` / `super + shift + n` | Close notification / close all |
| `super + ctrl + n` / `super + ctrl + shift + h` | Notification actions / history |
| `Print` / `alt + Print` / `ctrl + Print` | Screenshot screen / area / window |
| `shift + Print` | Start recording (menu) / stop |
| Volume / brightness keys | Change it, with an on-screen popup |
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
picom/        compositor (animations, screentone shader)
eww/          dashboard, popups and power menu (scripts/ for their data)
touchegg/     pinch gestures
libinput-gestures.conf
x11/          Xresources (DPI)
```
