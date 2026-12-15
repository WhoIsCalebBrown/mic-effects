# Microphone Effects for Omarchy

A system-wide virtual microphone and a console-style effects rack for the
Omarchy Shell. Pick **Microphone Effects** in Zoom, Meet, Discord, OBS, or any
other PipeWire application, then shape the sound from the bar.

Everything runs locally on the CPU. The plugin does not access the network,
and unlike a virtual-camera plugin it needs no root setup.

![Microphone Effects console rack](preview.png)

## Features

- Input/output meters, mute, monitor, input selection, and output naming
- Reorderable high-pass, hum removal, noise reduction, gate, compressor,
  de-esser, parametric EQ, pitch, voice-FX, and reverb stages
- Auto-tune with a clickable piano, key/scale guidance, speed, amount, and custom note latching
- Pitch and formant shifting, doubler, tape, ring modulation, and megaphone
- Room, hall, cathedral, echo, and underwater spaces
- Slap and long delays, parallel compression, a movable boost limiter, dry/wet controls, and editable user presets
- Optional per-microphone settings

## Install

```bash
omarchy plugin add https://github.com/WhoIsCalebBrown/mic-effects.git --enable
```

The service builds its small C++ PipeWire daemon on first load. Omarchy already
ships the usual build tools; if any are missing, the log names the exact
packages and the command to install them:

```bash
cat ~/.cache/mic-effects/install.log
```

The runtime depends on `pipewire`, `python`, `python-numpy` and `rnnoise` (0.2); building requires `gcc`, `make`, and
`pkgconf`. No OpenCV, ONNX models, kernel module, or privileged helper is used.

When installed on a machine that previously used the microphone built into
Camera Effects, the installer imports that microphone configuration once and
leaves the original file untouched.

## Remove

Remove the unprivileged runtime first, then let Omarchy remove the plugin:

```bash
cd ~/.config/omarchy/plugins/whoiscalebbrown.mic-effects
./install.sh --uninstall
omarchy plugin remove whoiscalebbrown.mic-effects
```

The uninstall keeps `~/.config/mic-effects/config.json` so reinstalling does
not discard your presets. Delete that file separately if you also want to
remove the saved settings.

## Use

Click the microphone icon to open the rack. Right-click the icon to mute. A lit
stage in the signal-chain rail is engaged; select one to edit it, or use the
arrow buttons to move it earlier or later in the chain. Double-click a knob or
fader to return it to its default.

Channel presets can be used as-is or selected, adjusted, renamed, and updated.
Saving over a built-in creates a personal override; **Restore** removes that
override without deleting the factory preset. **Save new** captures the current
rack as another named preset.

### Studio presets (48 kHz)

**Studio Smooth** uses local RNNoise 0.2, a six-band speech EQ, soft-knee
RMS compression, a downward expander and a spectral de-esser. It adds 60 ms
of processing delay. **Night Flight** adds fast minor-scale pitch correction,
doubling, tape, delay and a dark hall. Set the song key in Pitch; existing
latched notes take priority. Use direct monitoring if latency is distracting.

The **Studio** switch in NR selects these algorithms for NR, COMP, GATE and
DE-ESS together. The individual Engage switches still bypass their own stages.
Studio maps the compressor threshold down to −48 dB and caps expansion at
13 dB. Its de-esser amount controls maximum reduction (0–9 dB), focused at
4–5 kHz. Non-48 kHz streams use the classic processors. Older presets keep
the classic algorithms. Install `rnnoise` before upgrading the daemon.

In the Pitch stage, the piano outlines the notes in the selected key and scale.
Click a piano key to start a custom latch and add or remove allowed notes; use
**Use key + scale** to clear the custom latch.

For feedback-free monitoring, use headphones before enabling **Mon**.

### Studio tools and listening tests (v1.3)

**Direct** is flat, **Low Latency** uses classic dynamics without buffered
noise reduction, and **Balanced** uses RNNoise without the Studio expander
or de-esser. Estimated fixed DSP delay excludes hardware, graph and app
buffering. At 48 kHz Balanced adds 30 ms, Studio Smooth 60 ms. For a different
sound try Broadcast, Crystal or Late Night. Ctrl-scroll the bar icon to switch
presets. Use the preset menu to search, star favourites, undo or redo.

In NR, select Auto, Classic, RNNoise or Off. Speech uses RNNoise confidence;
Keys attenuates short transients and Floor tracks quiet background levels.
These options are off by default. Studio adds compressor timing, ratio,
knee, detection and makeup controls, and adjustable de-esser frequency,
width and sensitivity. In EQ, drag and release a band, scroll to adjust Q,
or double-click to reset gain. Freeze holds the spectrum. The 400 ms input
loudness meter is calibrated for 48 kHz. Click CLIP to clear the latch.

Enhance chips toggle individual processors. Right-click an enabled chip to
cycle its strength. Multiband compression and saturation share one control.
Room tail attenuates quiet reflections; it does not reconstruct dry speech.
The optional 4× intersample guard estimates peaks, not a certified true-peak
ceiling. Feedback guard affects local monitoring only. Use headphones.

**Mic Lab:** Choose Normal voice and record a 10–30 second take, then save
A and B settings and preview them against that take. Previews render offline,
RMS-matched with gain and peak limits. Play or loop the processed take to
hear it. Solo EQ band and Solo S range isolate frequencies in the selected
recording, not the live microphone. For calibration record every listed take,
then Analyze set. Review the suggestions and listen before explicitly applying.
Changing live rack controls still affects calls; tune outside a meeting.
Takes live in a private runtime directory until Clean takes or session cleanup.
Export WAV to keep one. Playback goes to the default sink, so avoid loopback
routing. Recording and playback use `pw-record` and `pw-play`.

### Shortcuts and automation

The installer places these commands under `~/.local/bin`. Examples:

```bash
mic-effects status
mic-effects presets
mic-effects preset "Studio Smooth"
mic-effects toggle                 # toggle mute, not effects
mic-effects bypass                 # toggle effects
mic-effects privacy                # Pulse-compatible clients, via pactl
mic-effects cough --seconds 3
mic-effects mute
mic-effects ptt                    # unmute until Ctrl-C or disconnect
mic-effects export studio-smooth smooth.json
mic-effects import smooth.json     # requires an unused key
mic-effects profile add Vesktop meeting --priority 10
mic-effects profile enable
mic-effects profile watch          # foreground; Ctrl-C to stop
```

Map commands to compositor shortcuts as needed. Profile watching is opt-in;
the highest-priority matching application changes the one shared microphone
for **all** callers. An explicit mute supersedes a temporary hold. Backups
of the previous settings are kept beside `config.json` as `config.json.bak`.

For music try Neon, Dreamscape, Dark Matter or Vocoder. Pitch includes
humanization, vibrato retention and scale-based harmony. To drive the active
pitch correction from ALSA MIDI, find a port with `aconnect -l`, then run
`mic-effects-midi --port CLIENT:PORT` (requires `alsa-utils`). Held notes are
temporary. Telephone and Intercom are voice effects, not routing options.

### Mix Guitarix into the virtual mic

Start Guitarix and select your guitar input in its usual routing. In the
Microphone Effects panel, expand **Route** and choose the **Vocal** channel
that carries your voice. For example, with a guitar on input 1 (left) and a
vocal mic on input 2 (right), choose **Right**. This keeps the raw guitar out
of the vocal effects. Use **Both** for the usual mono mix of the input device.

Turn on **Guitarix → Mix** and adjust **Level**. The virtual mic combines
Guitarix’s stereo output into mono and adds it after the vocal rack. Select
**Microphone Effects** as the microphone in each app that should hear the mix.
You can change vocal presets independently of the guitar level. When Guitarix
closes, your voice continues, and the guitar rejoins when Guitarix reopens.
**Mon** and the rack meters follow the vocal channel. Use Guitarix’s normal
monitor output to hear the guitar locally. **Mute** silences both signals for apps.

The daemon is also available from a terminal:

```bash
mic-effects-server status
mic-effects-server quit
```

## Camera Effects compatibility

This project began as the microphone half of
[alanfortlink/camera-effects](https://github.com/alanfortlink/camera-effects).
It is now independent: it owns its daemon, socket, settings, PipeWire node, and
build. If Camera Effects is also installed, use only one of the two virtual
microphones. A companion Camera Effects change that disables its legacy mic
provider when this plugin is present is planned for upstream submission.

If Camera Effects previously hid your raw microphones, turn that option off
before removing it. This plugin's own optional hide helper uses separately
named WirePlumber files and never enables itself automatically.

## Development

After editing factory presets or `micPresetBase`, run `node scripts/catalog.cjs` and commit both generated catalogs. `./install.sh --check` returns 3 for stale runtime inputs, even without Git metadata.

```bash
omarchy plugin validate .
make -C daemon clean all
./install.sh
```

Run `make -C daemon test-guitarix` to check the routing with synthetic voice
and guitar tones. It starts a private PipeWire session and requires WirePlumber
0.5 or later, Python 3, `dbus-run-session`, and the PipeWire JACK tools and headers.

The QML plugin hot-reloads when developed from
`~/.config/omarchy/plugins/whoiscalebbrown.mic-effects/`. The daemon and its
state are deliberately separate:

- socket: `$XDG_RUNTIME_DIR/mic-effects/ctl.sock`
- settings: `$XDG_CONFIG_HOME/mic-effects/config.json`
- installed runtime: `~/.local/lib/mic-effects/`

## Credits and license

The original PipeWire integration and microphone DSP were created in Camera
Effects by tank (alanfortlink). Caleb Brown extracted the audio system and
developed the console rack, reorderable processing, parametric EQ, pitch and
formant controls, advanced vocal effects, presets, and standalone lifecycle.

MIT licensed. See [LICENSE](LICENSE) and
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
