#!/bin/bash

source "$HOME/.config/awesome/scripts/i18n.sh"

SDDM_BG_DIR="/usr/share/sddm/backgrounds"
SDDM_BG_FILE="$SDDM_BG_DIR/sddm_wallpaper.jpg"
DIR_FONDOS="$HOME/fondos"

[ ! -d "$DIR_FONDOS" ] && notify-send -u critical "$(t common.error)" "$(tsub wp.dir_missing "$DIR_FONDOS")" && exit 1

WALLPAPER=$(find "$DIR_FONDOS" -maxdepth 1 -type f \( -name "*.png" -o -name "*.jpg" -o -name "*.jpeg" -o -name "*.webp" -o -name "*.gif" \) \
    | sed "s|$DIR_FONDOS/||" \
    | sort \
    | rofi -dmenu -p "$(t sddm.prompt)" \
        -theme "$HOME/.config/awesome/theme/rofi-menu.rasi" \
        -no-custom)

[ -z "$WALLPAPER" ] && exit 0

sudo /usr/local/lib/awesome-menu-admin/system-menu-admin.sh sddm-bg "$WALLPAPER" 2>/dev/null

notify-send -i wallpaper "$(t sddm.prompt)" "$(tsub sddm.changed "$WALLPAPER")"
