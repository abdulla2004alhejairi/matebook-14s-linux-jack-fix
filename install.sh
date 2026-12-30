#!/usr/bin/env bash
# Install / update the MateBook 14s audio jack fix from this folder.
# Run with: sudo ./install.sh
set -e
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
cd "$(dirname "$(readlink -f "$0")")"
U=${SUDO_USER:?run via sudo from your user account}
H=$(getent passwd "$U" | cut -d: -f6)

# safety: only for the Conexant CX11880 codec this was written and tested on
if ! grep -q "Vendor Id: 0x14f11f86" /proc/asound/card0/codec#0 2>/dev/null && [ "$1" != "--force" ]; then
  echo "This fix is for the Conexant CX11880 codec (Huawei MateBook 14s / similar)."
  echo "card0 codec is: $(sed -n 's/^Codec: //p' /proc/asound/card0/codec#0 2>/dev/null || echo unknown)"
  echo "Not installing. Use --force only if you know your hardware matches."
  exit 1
fi
command -v hda-verb >/dev/null || { echo "hda-verb not found: pacman -S alsa-tools"; exit 1; }

# root part: speaker-amp service
install -m 755 huawei-jack-amp /usr/local/bin/huawei-jack-amp
install -m 644 huawei-jack-amp.service /etc/systemd/system/huawei-jack-amp.service
systemctl daemon-reload
systemctl enable huawei-jack-amp.service
systemctl restart huawei-jack-amp.service

# user part: symlinks to this folder (so edits here take effect)
sudo -u "$U" mkdir -p "$H/.local/bin" "$H/.config/pipewire/pipewire.conf.d"
sudo -u "$U" ln -sfn "$PWD/audio-jack-route" "$H/.local/bin/audio-jack-route"
sudo -u "$U" ln -sfn "$PWD/50-builtin-mic.conf" "$H/.config/pipewire/pipewire.conf.d/50-builtin-mic.conf"
sudo -u "$U" mkdir -p "$H/.config/wireplumber/wireplumber.conf.d"
sudo -u "$U" ln -sfn "$PWD/52-soft-mixer.conf" "$H/.config/wireplumber/wireplumber.conf.d/52-soft-mixer.conf"
sudo -u "$U" ln -sfn "$PWD/60-tidy-devices.conf" "$H/.config/wireplumber/wireplumber.conf.d/60-tidy-devices.conf"

systemctl --no-pager status huawei-jack-amp.service | head -4
echo
echo "Installed. If the card isn't on Pro Audio yet (as your user):"
echo "  pactl set-card-profile alsa_card.pci-0000_00_1f.3-platform-skl_hda_dsp_generic pro-audio"
echo "  systemctl --user restart pipewire pipewire-pulse wireplumber"
