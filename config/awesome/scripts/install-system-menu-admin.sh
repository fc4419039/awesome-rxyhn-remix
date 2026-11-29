#!/bin/bash
set -eu

[ "$(id -u)" -eq 0 ] || { printf 'ERROR: ejecuta con sudo\n' >&2; exit 1; }

user="${1:-${SUDO_USER:-}}"
case "$user" in
    ''|*/*|.*) printf 'ERROR: SUDO_USER no válido\n' >&2; exit 1 ;;
esac

home="/home/$user"
helper_src="$home/.config/awesome/scripts/system-menu-admin.sh"
helper_dir="/usr/local/lib/awesome-menu-admin"
helper_dst="$helper_dir/system-menu-admin.sh"
rule_old="/etc/sudoers.d/99-awesome-menu"
rule_legacy="/etc/sudoers.d/awesome-system-menu"
rule_first="/etc/sudoers.d/first-run"
rule_new="/etc/sudoers.d/99-awesome-menu-admin"

[ -f "$helper_src" ] || { printf 'ERROR: falta %s\n' "$helper_src" >&2; exit 1; }
bash -n "$helper_src"

backup_file() {
    local file="$1" name
    [ -f "$file" ] || return 0
    name=$(basename "$file")
    cp "$file" "$home/sudoers-$name.backup"
    chown "$user:" "$home/sudoers-$name.backup"
}

install -d -m 755 "$helper_dir"
install -o root -g root -m 755 "$helper_src" "$helper_dst"
printf '%s\n' "$user ALL=(root) NOPASSWD: $helper_dst" > "$rule_new"
chmod 440 "$rule_new"

visudo -cf "$rule_new" || { printf 'ERROR: regla inválida, se conservan las anteriores\n' >&2; exit 1; }

backup_file "$rule_old"
backup_file "$rule_legacy"
rm -f "$rule_old" "$rule_legacy"

if [ -f "$rule_first" ]; then
    backup_file "$rule_first"
    filtered=$(mktemp)
    grep -vF \
        -e "$user ALL=(ALL) NOPASSWD: /usr/bin/systemctl" \
        -e "$user ALL=(ALL) NOPASSWD: /usr/bin/ufw" \
        -e "$user ALL=(ALL) NOPASSWD: /usr/bin/ufw-docker" \
        "$rule_first" > "$filtered" || true
    if ! cmp -s "$filtered" "$rule_first"; then
        install -o root -g root -m 440 "$filtered" "$rule_first"
    fi
    rm -f "$filtered"
fi

visudo -c

printf '\nRegla instalada:\n'
cat "$rule_new"
printf '\nPermisos efectivos:\n'
sudo -nu "$user" sudo -n -l
