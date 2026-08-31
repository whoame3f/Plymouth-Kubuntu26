#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/lib/common.sh"

if [[ $EUID -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

if [[ -f "$BACKUP_ROOT/LAST_BACKUP" ]]; then
    BACKUP="$(cat "$BACKUP_ROOT/LAST_BACKUP")"
else
    BACKUP="$(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %p\n' 2>/dev/null |
              sort -nr | head -n1 | cut -d' ' -f2- || true)"
fi

[[ -n "${BACKUP:-}" && -d "$BACKUP" ]] || die "backup tidak ditemukan."

KERNEL="$(cat "$BACKUP/kernel.txt")"
INITRD="/boot/initrd.img-$KERNEL"
OLD_TARGET="$(cat "$BACKUP/current-theme-target.txt" 2>/dev/null || true)"

[[ -s "$BACKUP/initrd.img" ]] || die "backup initrd tidak ditemukan."

echo "Rollback backup : $BACKUP"
echo "Kernel          : $KERNEL"
echo "Previous theme  : ${OLD_TARGET:-automatic}"

if [[ -f "$BACKUP/plymouthd.conf.absent" ]]; then
    rm -f -- "$PLY_CONF"
else
    install -D -o root -g root -m 0644 "$BACKUP/plymouthd.conf" "$PLY_CONF"
fi

if [[ -f "$BACKUP/dracut.conf.absent" ]]; then
    rm -f -- "$DRACUT_CONF"
else
    install -D -o root -g root -m 0644 "$BACKUP/dracut.conf" "$DRACUT_CONF"
fi

if [[ -f "$BACKUP/initramfs-tools.modules.absent" ]]; then
    rm -f -- /etc/initramfs-tools/modules
else
    install -D -o root -g root -m 0644 \
      "$BACKUP/initramfs-tools.modules" /etc/initramfs-tools/modules
fi

if [[ "$OLD_TARGET" == "$PLY_FILE" && -d "$BACKUP/existing-theme-dir" ]]; then
    rm -rf -- "$THEME_DEST"
    cp -a "$BACKUP/existing-theme-dir" "$THEME_DEST"
    update-alternatives --install "$ALT_LINK" default.plymouth "$PLY_FILE" 125
    update-alternatives --set default.plymouth "$PLY_FILE"
elif [[ -n "$OLD_TARGET" && -f "$OLD_TARGET" ]]; then
    update-alternatives --install "$ALT_LINK" default.plymouth "$OLD_TARGET" 100 || true
    update-alternatives --set default.plymouth "$OLD_TARGET"
else
    update-alternatives --auto default.plymouth
fi

if [[ "$OLD_TARGET" != "$PLY_FILE" ]] &&
   update-alternatives --list default.plymouth 2>/dev/null | grep -Fxq "$PLY_FILE"; then
    update-alternatives --remove default.plymouth "$PLY_FILE" || true
fi

if [[ "$OLD_TARGET" != "$PLY_FILE" ]]; then
    rm -rf -- "$THEME_DEST"
fi

install -o root -g root -m 0600 "$BACKUP/initrd.img" "$INITRD"

echo
echo "ROLLBACK SUCCESS"
echo "Initrd dan konfigurasi sebelum instalasi telah dikembalikan."
echo "GRUB, firmware, Secure Boot, dan Windows tidak disentuh."
