# MateBook 14s headphone-jack / external speaker fix (Linux, Conexant CX11880)

Fixes 3.5mm jack audio on the **Huawei MateBook 14s (HKD-W)** on Linux. Tested on CachyOS (Arch-based)
with PipeWire 1.6, WirePlumber 0.5 and kernel 7.3.

**Symptoms this fixes**
- A speaker or headphones plugged into the jack get no sound, and audio keeps coming out of the laptop speakers.
- Sound goes to the jack *and* the internal speakers (you can feel the laptop vibrate).
- After unplugging, the laptop speakers stay silent.
- Videos pause, or audio lags, every time you plug in or unplug.

**Hardware it was tested on:** Intel SOF card `sof-hda-dsp` (`skl_hda_dsp_generic`), codec
**Conexant CX11880** (vendor `0x14f11f86`, subsystem `0x152d1349`). Check yours with:
```
head -5 /proc/asound/card0/codec#0
```
The installer refuses to run on any other codec unless you pass `--force`. Other Huawei/Honor laptops with
the CX11880 or CX8070 may have the same problem, but they are untested.

## Why it happens
1. **The output doesn't switch.** The UCM config splits the jack ("Headphones") and the internal speakers into
   separate profiles. WirePlumber doesn't switch between them reliably, and each switch destroys the output
   device, so browsers pause playback and there's a delay.
2. **The internal speakers keep playing.** Their amplifier stays enabled even when the driver mutes the speaker
   pin. Turning off EAPD on pin `0x17` silences it, but the driver restores its cached pin state every time
   the codec wakes from runtime suspend.
3. **The internal speakers are fed by the Headphone amp.** The Speaker profile mutes that amp, so the laptop
   goes silent after unplugging ([alsa-ucm-conf#863](https://github.com/alsa-project/alsa-ucm-conf/issues/863)).

## What this installs
| Piece | Installed to | What it does |
|---|---|---|
| `huawei-jack-amp` + `.service` | `/usr/local/bin`, `/etc/systemd/system` (root) | Polls the `Headphone Jack` control every 0.3s. **Jack in:** speaker EAPD off, GPIO1 driven low. **Jack out:** EAPD on, GPIO1 back to default. Keeps the Headphone amp unmuted on every poll (shutdown saves it muted and alsa-restore brings that back at boot, silencing the speakers). Sets it and Master to 0 dB once at start, then leaves them alone so they don't fight the volume slider. Starts after `alsa-restore.service`. Keeps the codec powered (`power/control=on`), so the driver can't undo it. |
| `50-builtin-mic.conf` | symlink in `~/.config/pipewire/pipewire.conf.d/` | In the Pro Audio profile, the built-in mic is a 4-channel source with signal only on aux0/aux1. This exposes it as a normal stereo **"Built-in Microphone"**. |
| `52-soft-mixer.conf` | symlink in `~/.config/wireplumber/wireplumber.conf.d/` | Software volume for the card. On HiFi profiles the slider otherwise moves the "Speaker" control, which does nothing audible because the speakers hang off the Headphone amp. Harmless on Pro Audio, which is software volume anyway. |
| `60-tidy-devices.conf` | symlink in `~/.config/wireplumber/wireplumber.conf.d/` | Pro Audio exposes every raw PCM, which floods the volume panel. This disables HDMI 1-3, Deep Buffer and DMIC16kHz, hides the raw 4-channel DMIC, and renames what is left to **"Speakers / Headphones"** and **"Headset Microphone"**. To get HDMI/DP audio back, remove the first rule. |
| `audio-jack-route` | symlink in `~/.local/bin` | Manual tool: `sudo audio-jack-route hp|spk|status`, or `audio-jack-route test` (plays a beep, then switches to the jack). |

You also switch the card to the **Pro Audio** profile. That gives one fixed output that never disappears, so
apps don't pause. Volume becomes software volume and works for both outputs.

## Install
```
sudo pacman -S alsa-tools          # provides hda-verb
git clone https://github.com/abdulla2004alhejairi/matebook-14s-linux-jack-fix
cd matebook-14s-linux-jack-fix
sudo ./install.sh
```
Then, as your normal user:
```
pactl set-card-profile alsa_card.pci-0000_00_1f.3-platform-skl_hda_dsp_generic pro-audio
systemctl --user restart pipewire pipewire-pulse wireplumber
pactl set-default-sink   alsa_output.pci-0000_00_1f.3-platform-skl_hda_dsp_generic.pro-output-0
pactl set-default-source builtin_mic
```
(If your card has a different name, check `pactl list cards short` and `pactl list sinks short`.)
WirePlumber remembers the profile and defaults across reboots.

Test: play something, then plug in and unplug. Sound should move between the jack and the laptop
speakers within about a third of a second, with no pause.

## Uninstall
```
sudo ./uninstall.sh
```
Then choose a HiFi profile in your desktop's sound settings.

## Troubleshooting
- **Logs:** `journalctl -u huawei-jack-amp -n 20` shows `jack: on/off` on every plug event.
- **Silence while plugged in:** push the plug in all the way. The jack sense is touchy, and a half-inserted
  plug can be detected without making audio contact, or the other way round.
- **Jack sense drops out on its own:** try removing the three GPIO1 lines from `to_jack` in
  `huawei-jack-amp` and re-run `sudo ./install.sh`. They come from a CX8070 fix and may not be needed.
- **Test the routing by hand:** `audio-jack-route test`.
- **Volume keys/slider do nothing, or the volume snaps back to 100%:** you have an older `huawei-jack-amp`
  that re-applied 0 dB every poll, or `52-soft-mixer.conf` is missing. Update and re-run `sudo ./install.sh`,
  then `systemctl --user restart wireplumber`.
- **Laptop speakers silent after every boot until you unmute Headphone in alsamixer:** same fix (older
  versions only re-enabled the Headphone amp on plug events).

## If the kernel fixes this properly
Uninstall, pick a HiFi profile and test. If the internal speakers go quiet when you plug in and come back
when you unplug, you don't need this anymore.

## Credits
The codec verbs (`0x17 0x70C` EAPD, GPIO1 on node `0x1`) were first found by
[Qianxuanlingtian/Matebook14s-Audio-Fix](https://github.com/Qianxuanlingtian/Matebook14s-Audio-Fix) and
[philipperoubert's toggle script](https://gist.github.com/philipperoubert/a4dd97bd94c78a588147c044000a87da).
The Headphone-amp finding is from [alsa-ucm-conf#863](https://github.com/alsa-project/alsa-ucm-conf/issues/863).
This repo adds automatic jack-following, the runtime-PM workaround, the no-pause Pro Audio setup and the mic remap.

## License
MIT
