#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/lib/common.sh"

if [[ $EUID -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

echo "== WHOAMI Cyber V2 / Kubuntu real-device preflight =="

for command_name in lspci modinfo plymouth update-alternatives sha256sum file mokutil efibootmgr lsblk; do
    require_command "$command_name"
done

if command -v systemd-detect-virt >/dev/null 2>&1 &&
   [[ "$(systemd-detect-virt 2>/dev/null || true)" != none ]]; then
    die "edisi ini hanya untuk perangkat fisik; virtualisasi terdeteksi."
fi

. /etc/os-release
case "${ID:-}:${ID_LIKE:-}" in
    ubuntu:*|*:ubuntu*|kubuntu:*) ;;
    *) die "OS bukan keluarga Ubuntu/Kubuntu: ${PRETTY_NAME:-unknown}" ;;
esac

KERNEL="$(uname -r)"
INITRD="/boot/initrd.img-$KERNEL"
[[ -s "$INITRD" ]] || die "initrd kernel aktif tidak ditemukan: $INITRD"

GENERATOR="$(detect_generator "$INITRD")"
case "$GENERATOR" in
    dracut)
        require_command dracut
        require_command lsinitrd
        ;;
    initramfs-tools)
        require_command update-initramfs
        require_command lsinitramfs
        ;;
esac

mapfile -t GPU_DRIVERS < <(detect_gpu_drivers)
[[ ${#GPU_DRIVERS[@]} -gt 0 ]] || die "driver GPU aktif tidak terdeteksi."

supported_count=0
for gpu_driver in "${GPU_DRIVERS[@]}"; do
    if is_virtual_gpu_driver "$gpu_driver"; then
        die "driver virtual '$gpu_driver' terdeteksi; gunakan paket VM, bukan edisi real-device."
    fi
    if is_supported_real_gpu_driver "$gpu_driver"; then
        supported_count=$((supported_count + 1))
    else
        warn "driver display belum tervalidasi oleh installer: $gpu_driver"
    fi
done
[[ $supported_count -gt 0 ]] || die "tidak ada driver GPU real-device yang didukung."

mapfile -t EARLY_DRIVERS < <(build_early_driver_list)
[[ ${#EARLY_DRIVERS[@]} -gt 0 ]] || die "modul early-KMS tidak dapat disiapkan."

if printf '%s\n' "${GPU_DRIVERS[@]}" | grep -qx nvidia; then
    if [[ ! -r /sys/module/nvidia_drm/parameters/modeset ]]; then
        die "driver NVIDIA aktif tetapi nvidia_drm belum dimuat; early graphical boot belum aman."
    fi
    if ! grep -qiE '^(Y|1)$' /sys/module/nvidia_drm/parameters/modeset; then
        die "NVIDIA DRM modeset belum aktif; jangan install theme sebelum konfigurasi GPU diperbaiki."
    fi
    if secure_boot_enabled && [[ -z "$(modinfo -k "$KERNEL" -F signer nvidia 2>/dev/null)" ]]; then
        die "Secure Boot aktif tetapi modul NVIDIA tidak memiliki signer yang terdeteksi."
    fi
fi

windows_entry_present ||
    die "Windows Boot Manager tidak terdeteksi. Verifikasi dual-boot sebelum instalasi."

PLUGIN_DIR="$(plymouth --get-splash-plugin-path 2>/dev/null || true)"
[[ -n "$PLUGIN_DIR" && -e "$PLUGIN_DIR/script.so" ]] ||
    die "plugin Plymouth script.so tidak ditemukan."

if ! grep -qw splash /proc/cmdline; then
    die "kernel aktif tidak memakai parameter 'splash'. Perbaiki GRUB secara manual sebelum install."
fi

THEME_SRC="$ROOT/theme/$THEME"
[[ -s "$THEME_SRC/$THEME.plymouth" ]] || die "metadata theme hilang."
[[ -s "$THEME_SRC/$THEME.script" ]] || die "script theme hilang."

png_count="$(find "$THEME_SRC" -maxdepth 1 -type f -name '*.png' | wc -l)"
[[ "$png_count" -ge 50 ]] || die "aset PNG tidak lengkap: $png_count"

while IFS= read -r -d '' png_file; do
    file "$png_file" | grep -q 'PNG image data' || die "PNG tidak valid: $png_file"
done < <(find "$THEME_SRC" -maxdepth 1 -type f -name '*.png' -print0)

if [[ -f "$ROOT/SHA256SUMS" ]]; then
    (cd "$ROOT" && sha256sum -c SHA256SUMS >/dev/null) || die "checksum paket tidak valid."
fi

boot_mount=/boot
mountpoint -q /boot 2>/dev/null || boot_mount=/
available_mb="$(df -Pm "$boot_mount" | awk 'NR==2 {print $4}')"
initrd_mb="$(( ($(stat -c %s "$INITRD") + 1048575) / 1048576 ))"
required_mb="$((initrd_mb + 100))"
[[ "$available_mb" -ge "$required_mb" ]] ||
    die "ruang kosong $boot_mount hanya ${available_mb} MB; minimal ${required_mb} MB diperlukan."
root_available_mb="$(df -Pm / | awk 'NR==2 {print $4}')"
[[ "$root_available_mb" -ge "$required_mb" ]] ||
    die "ruang kosong / hanya ${root_available_mb} MB; minimal ${required_mb} MB diperlukan untuk backup."

echo "OS              : ${PRETTY_NAME:-unknown}"
echo "Kernel          : $KERNEL"
echo "Generator initrd: $GENERATOR"
echo "GPU driver      : ${GPU_DRIVERS[*]}"
echo "Early drivers   : ${EARLY_DRIVERS[*]}"
echo "Secure Boot     : $(mokutil --sb-state 2>/dev/null || echo unknown)"
echo "Windows entry   : detected"
echo "Theme PNG       : $png_count"
echo "Free $boot_mount      : ${available_mb} MB"
echo "Free /          : ${root_available_mb} MB"
echo
echo "PRECHECK PASSED. Belum ada perubahan sistem yang dilakukan."
