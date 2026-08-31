#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

duration="${1:-10}"
[[ "$duration" =~ ^[0-9]+$ && "$duration" -ge 3 && "$duration" -le 30 ]] || {
    echo "Usage: sudo ./test-theme.sh [3-30 seconds]"
    exit 2
}

active_tty="$(tty 2>/dev/null || true)"
[[ "$active_tty" =~ ^/dev/tty[0-9]+$ ]] || {
    echo "ERROR: test hanya boleh dari TTY lokal, bukan SSH atau terminal desktop."
    echo "TTY saat ini: ${active_tty:-unknown}"
    exit 1
}

cleanup() {
    plymouth quit >/dev/null 2>&1 || true
    pkill -x plymouthd >/dev/null 2>&1 || true
}
trap cleanup EXIT INT TERM

cleanup
plymouthd --mode=boot --tty="$active_tty" --kernel-command-line="quiet splash"
plymouth show-splash
sleep "$duration"
plymouth quit
echo "Test selesai dan Plymouth telah dihentikan."
