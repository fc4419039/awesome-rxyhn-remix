#!/usr/bin/env bash
set -uo pipefail

STATE_FILE="/tmp/volume-active-app"
ICON_DIR="$HOME/.config/awesome/theme/assets/icons"
ICON_SEARCH_DIRS=(
    "$ICON_DIR"
    /usr/share/icons/hicolor/{128x128,96x96,64x64,48x48,32x32}/apps
    /usr/share/icons/Papirus/{64x64,48x48,32x32}/apps
    /usr/share/pixmaps
)

find_icon_file() {
    local base="$1"
    local dir ext
    [[ -f "$base" ]] && { printf '%s\n' "$base"; return 0; }
    for dir in "${ICON_SEARCH_DIRS[@]}"; do
        [[ -d "$dir" ]] || continue
        for ext in png svg xpm; do
            if [[ -f "$dir/$base.$ext" ]]; then
                printf '%s\n' "$dir/$base.$ext"
                return 0
            fi
        done
    done
    return 1
}

icon_path() {
    local key="${1,,}"
    local -a bases=()
    case "$key" in
        *mpd*|*"music player daemon"*) bases=(mpd no_music) ;;
        *firefox*) bases=(firefox firefox-esr) ;;
        *spotify*) bases=(spotify) ;;
        *vlc*) bases=(vlc) ;;
        *chrom*) bases=(chromium google-chrome) ;;
        *opera*) bases=(opera opera-gx opera-beta opera-developer) ;;
        *kitty*) bases=(kitty) ;;
        *opencode*) bases=(opencode) ;;
        *ollama*) bases=(ollama) ;;
        *aider*) bases=(aider) ;;
        *) bases=("$key") ;;
    esac
    bases+=("$key" "${key// /}")
    local base dir file line desktop_name exec_name icon
    for base in "${bases[@]}"; do
        [[ -z "$base" ]] && continue
        find_icon_file "$base" && return 0
    done
    for dir in "$HOME/.local/share/applications" /usr/share/applications; do
        [[ -d "$dir" ]] || continue
        while IFS= read -r file; do
            desktop_name=""
            exec_name=""
            icon=""
            while IFS= read -r line; do
                case "$line" in
                    Name=*) desktop_name="${line#Name=}"; desktop_name="${desktop_name,,}" ;;
                    Exec=*) exec_name="${line#Exec=}"; exec_name="${exec_name##*/}"; exec_name="${exec_name%% *}"; exec_name="${exec_name,,}" ;;
                    Icon=*) icon="${line#Icon=}" ;;
                esac
            done < "$file"
            if [[ -n "$icon" ]] && { [[ "$desktop_name" == *"$key"* ]] || [[ "$exec_name" == *"$key"* ]]; }; then
                find_icon_file "$icon" && return 0
                printf '%s\n' "$icon"
                return 0
            fi
        done < <(find "$dir" -maxdepth 1 -name '*.desktop' 2>/dev/null)
    done
    return 1
}

app_for_id() {
    local id="$1"
    pactl list sink-inputs 2>/dev/null | awk -v id="$id" '
        /^Sink Input #/ { current = ($3 == "#" id) ? 1 : 0; next }
        current && /application.name = "/ {
            line = $0
            sub(/^[^"]*"/, "", line)
            sub(/"$/, "", line)
            print line
            exit
        }
    '
}

if [[ "${1:-}" == "--icon" ]]; then
    shift
    icon="$(icon_path "${*,,}")" || icon=""
    printf '%s\n' "${icon:-$ICON_DIR/volume.png}"
    exit 0
fi

if [[ "${1:-}" == "--watch" ]]; then
    while IFS= read -r line; do
        [[ "$line" == *"sink-input"* ]] || continue
        if [[ "$line" =~ \#([0-9]+) ]]; then
            id="${BASH_REMATCH[1]}"
            name="$(app_for_id "$id")"
            if [[ -n "$name" ]]; then
                printf '%s %s\n' "$(date +%s)" "$name" > "$STATE_FILE"
            fi
        fi
    done < <(pactl subscribe 2>/dev/null)
    exit 0
fi

if [[ -r "$STATE_FILE" ]]; then
    read -r stamp name < "$STATE_FILE" || true
    now="$(date +%s)"
    if [[ -n "${name:-}" ]] && (( now - ${stamp:-0} <= 3 )); then
        printf '%s\n' "$name"
        exit 0
    fi
fi

printf 'system\n'
