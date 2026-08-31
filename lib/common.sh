#!/usr/bin/env bash

THEME="whoami-cyber-v2"
THEME_DEST="/usr/share/plymouth/themes/$THEME"
PLY_FILE="$THEME_DEST/$THEME.plymouth"
ALT_LINK="/usr/share/plymouth/themes/default.plymouth"
PLY_CONF="/etc/plymouth/plymouthd.conf"
DRACUT_CONF="/etc/dracut.conf.d/40-whoami-cyber-real.conf"
BACKUP_ROOT="/var/backups/whoami-cyber-kubuntu-real-v2"

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

warn() {
    printf 'WARNING: %s\n' "$*" >&2
}

require_command() {
    command -v "$1" >/dev/null 2>&1 || die "command '$1' tidak ditemukan."
}

detect_generator() {
    local image="$1"
    local listing=""

    if command -v lsinitrd >/dev/null 2>&1; then
        listing="$(lsinitrd "$image" 2>/dev/null || true)"
        if grep -qE '(^|/)usr/lib/dracut|dracut modules:' <<<"$listing"; then
            printf '%s\n' dracut
            return
        fi
    fi

    if command -v update-initramfs >/dev/null 2>&1; then
        printf '%s\n' initramfs-tools
        return
    fi

    die "generator initrd aktif tidak dapat ditentukan."
}

detect_gpu_drivers() {
    lspci -nnk | awk '
        /VGA compatible controller|3D controller|Display controller/ {
            gpu = 1
            next
        }
        /^[^[:space:]]/ {
            gpu = 0
        }
        gpu && /^[[:space:]]*Kernel driver in use:/ {
            sub(/^.*Kernel driver in use:[[:space:]]*/, "")
            print
            gpu = 0
        }
    ' | sort -u
}

is_virtual_gpu_driver() {
    case "$1" in
        vboxvideo|vmwgfx|virtio_gpu|bochs_drm|qxl) return 0 ;;
        *) return 1 ;;
    esac
}

is_supported_real_gpu_driver() {
    case "$1" in
        i915|xe|amdgpu|nouveau|nvidia) return 0 ;;
        *) return 1 ;;
    esac
}

build_early_driver_list() {
    local detected_driver module_name
    local -a requested=()

    while IFS= read -r detected_driver; do
        [[ -n "$detected_driver" ]] || continue
        case "$detected_driver" in
            i915|xe|amdgpu|nouveau) requested+=("$detected_driver") ;;
            nvidia) requested+=(nvidia nvidia_modeset nvidia_drm) ;;
        esac
    done < <(detect_gpu_drivers)

    for module_name in "${requested[@]}"; do
        if modinfo -k "$(uname -r)" "$module_name" >/dev/null 2>&1; then
            printf '%s\n' "$module_name"
        fi
    done | awk '!seen[$0]++'
}

secure_boot_enabled() {
    command -v mokutil >/dev/null 2>&1 &&
    mokutil --sb-state 2>/dev/null | grep -qi 'enabled'
}

windows_entry_present() {
    local efi_entries=""

    if command -v efibootmgr >/dev/null 2>&1; then
        efi_entries="$(efibootmgr -v 2>/dev/null || true)"
        if grep -qi 'Windows Boot Manager' <<<"$efi_entries"; then
            return 0
        fi
    fi

    [[ -r /boot/grub/grub.cfg ]] &&
    grep -qi 'Windows Boot Manager' /boot/grub/grub.cfg
}

verify_theme_in_image() {
    local generator="$1"
    local image="$2"
    local listing

    if [[ "$generator" == dracut ]]; then
        listing="$(lsinitrd "$image" 2>/dev/null)" || return 1
    else
        listing="$(lsinitramfs "$image" 2>/dev/null)" || return 1
    fi

    grep -q "whoami-cyber-v2/whoami-cyber-v2.script" <<<"$listing" || return 1
    grep -qE 'plymouth/renderers/(drm|frame-buffer)\.so' <<<"$listing" || return 1
    grep -q 'plymouth/script.so' <<<"$listing" || return 1
}
