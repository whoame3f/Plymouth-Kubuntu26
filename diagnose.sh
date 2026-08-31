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

echo "== WHOAMI Plymouth diagnostics (read-only) =="
echo "OS        : $(. /etc/os-release; echo "${PRETTY_NAME:-unknown}")"
echo "Kernel    : $KERNEL"
echo "Cmdline   : $(cat /proc/cmdline)"
echo "Virtual   : $(systemd-detect-virt 2>/dev/null || echo unknown)"
echo "Generator : $(detect_generator "$INITRD")"
echo "Theme     : $(readlink -f "$ALT_LINK" 2>/dev/null || echo unknown)"
echo "SecureBoot: $(mokutil --sb-state 2>/dev/null || echo unknown)"
echo "Windows   : $(windows_entry_present && echo detected || echo not-detected)"
echo
echo "GPU controllers:"
lspci -nnk | grep -A5 -Ei 'VGA compatible controller|3D controller|Display controller' || true
echo
echo "DRM devices:"
ls -la /dev/dri 2>/dev/null || true
echo
echo "Framebuffer:"
cat /proc/fb 2>/dev/null || true
echo
echo "Plymouth services:"
systemctl status plymouth-start.service plymouth-quit-wait.service --no-pager 2>/dev/null || true
