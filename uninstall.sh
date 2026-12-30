#!/usr/bin/env bash
# Remove the audio jack fix and go back to stock behaviour. Run with: sudo ./uninstall.sh
set -e
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
U=${SUDO_USER:?run via sudo}; H=$(getent passwd "$U" | cut -d: -f6)
systemctl disable --now huawei-jack-amp.service 2>/dev/null || true
rm -f /etc/systemd/system/huawei-jack-amp.service /usr/local/bin/huawei-jack-amp
systemctl daemon-reload
echo auto > /sys/bus/hdaudio/devices/ehdaudio0D0/power/control 2>/dev/null || true
rm -f "$H/.local/bin/audio-jack-route" "$H/.config/pipewire/pipewire.conf.d/50-builtin-mic.conf" "$H/.config/wireplumber/wireplumber.conf.d/52-soft-mixer.conf" "$H/.config/wireplumber/wireplumber.conf.d/60-tidy-devices.conf"
echo "Removed. As your user, switch back to a HiFi profile:"
echo "  systemctl --user restart pipewire pipewire-pulse wireplumber"
echo "  then System Settings -> Sound -> Profile: HiFi (... Headphones ...) or (... Speaker)"
