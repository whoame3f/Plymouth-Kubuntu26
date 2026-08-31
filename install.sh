#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/lib/common.sh"

if [[ $EUID -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

if [[ "${1:-}" != "--confirm-backup" ]]; then
    echo "Installer tidak dijalankan."
    echo "Pastikan data penting dan BitLocker Recovery Key sudah dibackup."
    echo "Setelah itu gunakan: sudo ./install.sh --confirm-backup"
    exit 2
fi

"$ROOT/validate.sh"

KERNEL="$(uname -r)"
INITRD="/boot/initrd.img-$KERNEL"
GENERATOR="$(detect_generator "$INITRD")"
mapfile -t GPU_DRIVERS < <(detect_gpu_drivers)
mapfile -t EARLY_DRIVERS < <(build_early_driver_list)

STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$BACKUP_ROOT/$STAMP"
THEME_SRC="$ROOT/theme/$THEME"
CURRENT_TARGET="$(readlink -f "$ALT_LINK" 2>/dev/null || true)"

mkdir -p "$BACKUP"
printf '%s\n' "$CURRENT_TARGET" > "$BACKUP/current-theme-target.txt"
printf '%s\n' "$GENERATOR" > "$BACKUP/generator.txt"
printf '%s\n' "$KERNEL" > "$BACKUP/kernel.txt"
cp -a "$INITRD" "$BACKUP/initrd.img"
cp -a /etc/default/grub "$BACKUP/grub" 2>/dev/null || true
cp -a "$PLY_CONF" "$BACKUP/plymouthd.conf" 2>/dev/null || touch "$BACKUP/plymouthd.conf.absent"
cp -a "$DRACUT_CONF" "$BACKUP/dracut.conf" 2>/dev/null || touch "$BACKUP/dracut.conf.absent"
cp -a /etc/initramfs-tools/modules "$BACKUP/initramfs-tools.modules" 2>/dev/null ||
    touch "$BACKUP/initramfs-tools.modules.absent"
update-alternatives --query default.plymouth > "$BACKUP/default.plymouth.alternatives.txt" 2>/dev/null || true
lspci -nnk > "$BACKUP/lspci.txt"
lsblk -f > "$BACKUP/lsblk.txt"
efibootmgr -v > "$BACKUP/efibootmgr.txt" 2>/dev/null || true
mokutil --sb-state > "$BACKUP/secure-boot.txt" 2>/dev/null || true

if [[ -d "$THEME_DEST" ]]; then
    cp -a "$THEME_DEST" "$BACKUP/existing-theme-dir"
fi

restore_failure() {
    local failed_step="$1"
    trap - ERR
    set +e
    echo "ERROR: $failed_step"
    echo "Mengembalikan initrd dan konfigurasi sebelum instalasi..."

    cp -a "$BACKUP/initrd.img" "$INITRD"

    if [[ -f "$BACKUP/plymouthd.conf.absent" ]]; then
        rm -f -- "$PLY_CONF"
    else
        install -D -m 0644 "$BACKUP/plymouthd.conf" "$PLY_CONF"
    fi

    if [[ -f "$BACKUP/dracut.conf.absent" ]]; then
        rm -f -- "$DRACUT_CONF"
    else
        install -D -m 0644 "$BACKUP/dracut.conf" "$DRACUT_CONF"
    fi

    if [[ -f "$BACKUP/initramfs-tools.modules.absent" ]]; then
        rm -f -- /etc/initramfs-tools/modules
    else
        install -D -m 0644 "$BACKUP/initramfs-tools.modules" /etc/initramfs-tools/modules
    fi

    if [[ -n "$CURRENT_TARGET" && -f "$CURRENT_TARGET" ]]; then
        update-alternatives --set default.plymouth "$CURRENT_TARGET" || true
    else
        update-alternatives --auto default.plymouth || true
    fi

    rm -rf -- "$THEME_DEST"
    if [[ -d "$BACKUP/existing-theme-dir" ]]; then
        cp -a "$BACKUP/existing-theme-dir" "$THEME_DEST"
    fi
    exit 1
}

trap 'restore_failure "kegagalan tak terduga di sekitar baris $LINENO."' ERR

mkdir -p "$THEME_DEST"
cp -a "$THEME_SRC/." "$THEME_DEST/"
find "$THEME_DEST" -type f -exec chown root:root -- {} +
find "$THEME_DEST" -type f -exec chmod 0644 -- {} +

install -D -o root -g root -m 0644 "$ROOT/config/plymouthd.conf" "$PLY_CONF"
update-alternatives --install "$ALT_LINK" default.plymouth "$PLY_FILE" 125
update-alternatives --set default.plymouth "$PLY_FILE"

if [[ "$GENERATOR" == dracut ]]; then
    temp_conf="$(mktemp)"
    {
        printf '%s\n' 'add_dracutmodules+=" plymouth "'
        printf 'force_drivers+="'
        printf ' %s' "${EARLY_DRIVERS[@]}"
        printf ' "\n'
        printf '%s\n' 'install_items+=" /etc/plymouth/plymouthd.conf "'
    } > "$temp_conf"
    install -D -o root -g root -m 0644 "$temp_conf" "$DRACUT_CONF"
    rm -f -- "$temp_conf"

    echo "Rebuilding Dracut initrd for $KERNEL..."
    dracut --force "$INITRD" "$KERNEL" || restore_failure "Dracut rebuild gagal."
else
    mkdir -p /etc/initramfs-tools
    temp_modules="$(mktemp)"
    if [[ -f /etc/initramfs-tools/modules ]]; then
        awk '
            /^# WHOAMI-CYBER-REAL BEGIN$/ {skip=1; next}
            /^# WHOAMI-CYBER-REAL END$/   {skip=0; next}
            !skip {print}
        ' /etc/initramfs-tools/modules > "$temp_modules"
    fi
    {
        printf '%s\n' '# WHOAMI-CYBER-REAL BEGIN'
        printf '%s\n' "${EARLY_DRIVERS[@]}"
        printf '%s\n' '# WHOAMI-CYBER-REAL END'
    } >> "$temp_modules"
    install -o root -g root -m 0644 "$temp_modules" /etc/initramfs-tools/modules
    rm -f -- "$temp_modules"

    echo "Rebuilding initramfs-tools image for $KERNEL..."
    update-initramfs -u -k "$KERNEL" || restore_failure "update-initramfs gagal."
fi

verify_theme_in_image "$GENERATOR" "$INITRD" ||
    restore_failure "theme/renderer tidak lengkap di initrd hasil rebuild."

printf '%s\n' "$BACKUP" > "$BACKUP_ROOT/LAST_BACKUP"
trap - ERR

echo
echo "INSTALL SUCCESS"
echo "Backup          : $BACKUP"
echo "Theme           : $PLY_FILE"
echo "Generator initrd: $GENERATOR"
echo "GPU drivers     : ${GPU_DRIVERS[*]}"
echo "Early drivers   : ${EARLY_DRIVERS[*]}"
echo
echo "GRUB, Secure Boot, firmware, dan partisi Windows tidak diubah."
echo "Jalankan ./verify-installed.sh sebelum reboot."
