#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/lib/common.sh"

if [[ $EUID -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

KERNEL="$(uname -r)"
INITRD="/boot/initrd.img-$KERNEL"
GENERATOR="$(detect_generator "$INITRD")"

echo "== Installed-state verification =="
echo "Theme     : $(readlink -f "$ALT_LINK" 2>/dev/null || echo unknown)"
echo "Kernel    : $KERNEL"
echo "Generator : $GENERATOR"
echo "Cmdline   : $(cat /proc/cmdline)"

[[ "$(readlink -f "$ALT_LINK" 2>/dev/null)" == "$PLY_FILE" ]] ||
    die "default theme bukan WHOAMI V2."
grep -q '^Theme=whoami-cyber-v2$' "$PLY_CONF" ||
    die "$PLY_CONF tidak memilih WHOAMI V2."
verify_theme_in_image "$GENERATOR" "$INITRD" ||
    die "theme atau renderer tidak lengkap dalam initrd."

echo "GPU driver:"
detect_gpu_drivers | sed 's/^/  - /'
echo "Early driver files in initrd:"
if [[ "$GENERATOR" == dracut ]]; then
    lsinitrd "$INITRD" | grep -E '/(i915|xe|amdgpu|nouveau|nvidia(_drm|_modeset)?)\.ko' | head -n 30 || true
else
    lsinitramfs "$INITRD" | grep -E '/(i915|xe|amdgpu|nouveau|nvidia(_drm|_modeset)?)\.ko' | head -n 30 || true
fi

echo
echo "VERIFICATION PASSED. Reboot dapat dilakukan dari console lokal."
