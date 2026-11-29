#!/bin/bash
set -u

DRY=0
ACTION=""
SRC=""

err() { printf 'ERROR: %s\n' "$1" >&2; exit 1; }
run() {
    if [ "$DRY" -eq 1 ]; then
        printf 'DRY:'
        printf ' %q' "$@"
        printf '\n'
    else
        "$@"
    fi
}

valid_tz() {
    local z="$1"
    [[ "$z" =~ ^[A-Za-z0-9_+/-]+$ ]] || return 1
    [[ "$z" != *..* ]] || return 1
    [[ -f "/usr/share/zoneinfo/$z" ]] || return 1
}

valid_kb() {
    case "$1" in
        latam|us|es|uk|de|fr|it|pt|br|jp|kr|cn|ar|ru) return 0 ;;
        *) return 1 ;;
    esac
}

valid_locale() {
    case "$1" in
        es_MX.UTF-8|es_ES.UTF-8|en_US.UTF-8|en_GB.UTF-8|pt_BR.UTF-8|pt_PT.UTF-8|fr_FR.UTF-8|de_DE.UTF-8|it_IT.UTF-8|ja_JP.UTF-8|ko_KR.UTF-8|zh_CN.UTF-8|ru_RU.UTF-8|ar_SA.UTF-8) return 0 ;;
        *) return 1 ;;
    esac
}

valid_sddm_bg() {
    local name="$1" user="${SUDO_USER:-}"
    [[ -n "$user" && "$user" != */* && "$user" != .* ]] || return 1
    [[ -n "$name" && "$name" != */* && "$name" != . && "$name" != .. && "$name" != *$'\n'* ]] || return 1
    SRC="/home/$user/fondos/$name"
}

locale_ready() {
    locale -a 2>/dev/null | grep -qix "${1//UTF-8/utf8}"
}

if [ "${1:-}" = "check" ]; then
    DRY=1
    shift
elif [ "${1:-}" != "self-test" ] && [ "$(id -u)" -ne 0 ]; then
    err "este helper debe ejecutarse como root"
fi

ACTION="${1:-}"
[ -n "$ACTION" ] || err "falta acción"
shift

case "$ACTION" in
    tz)
        [ "$#" -eq 1 ] || err "tz requiere una zona"
        valid_tz "$1" || err "zona no válida: $1"
        run timedatectl set-timezone "$1"
        ;;
    kb)
        [ "$#" -eq 1 ] || err "kb requiere un layout"
        valid_kb "$1" || err "layout no válido: $1"
        run localectl set-x11-keymap "$1"
        ;;
    locale)
        [ "$#" -eq 1 ] || err "locale requiere un locale"
        valid_locale "$1" || err "locale no válido: $1"
        if ! locale_ready "$1"; then
            command -v localedef >/dev/null 2>&1 && run localedef -i "${1%.*}" -f UTF-8 "$1"
        fi
        if ! locale_ready "$1"; then
            if ! grep -q "^$1 UTF-8" /etc/locale.gen 2>/dev/null; then
                if [ "$DRY" -eq 1 ]; then
                    printf 'DRY: printf %q >> /etc/locale.gen\n' "$1 UTF-8"
                else
                    printf '%s UTF-8\n' "$1" >> /etc/locale.gen
                fi
            fi
            command -v locale-gen >/dev/null 2>&1 && run locale-gen
        fi
        run localectl set-locale "LANG=$1"
        ;;
    sddm-bg)
        [ "$#" -eq 1 ] || err "sddm-bg requiere un archivo"
        valid_sddm_bg "$1" || err "fondo no válido: $1"
        [[ -f "$SRC" && ! -L "$SRC" ]] || err "fondo no encontrado: $1"
        run cp -f -- "$SRC" /usr/share/sddm/backgrounds/sddm_wallpaper.jpg
        ;;
    self-test)
        fail=0
        check_ok() {
            if "$@"; then printf 'OK   %s\n' "$*"; else printf 'FAIL %s\n' "$*"; fail=1; fi
        }
        check_fail() {
            if "$@"; then printf 'FAIL %s (debió rechazarse)\n' "$*"; fail=1; else printf 'OK   rechazado: %s\n' "$*"; fi
        }
        check_ok valid_tz America/Mexico_City
        check_fail valid_tz 'America/Mexico_City; touch /tmp/pwn'
        check_fail valid_tz '../../etc/passwd'
        check_ok valid_kb latam
        check_fail valid_kb 'us; reboot'
        check_ok valid_locale es_MX.UTF-8
        check_fail valid_locale 'es_MX.UTF-8; id'
        check_ok valid_sddm_bg 'fondo con espacios.jpg'
        check_fail valid_sddm_bg '../evil.jpg'
        check_fail valid_sddm_bg '/etc/passwd'
        exit "$fail"
        ;;
    *)
        err "acción desconocida: $ACTION"
        ;;
esac
