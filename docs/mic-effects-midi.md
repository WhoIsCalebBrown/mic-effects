# MIDI effect mapping

`mic-effects-midi` keeps note latch behavior unchanged. Add `--mapping FILE` to opt in to configurable controls. The mapping file is JSON:

```json
{
  "cc": {"7": {"setting": "tempoBpm", "min": 40, "max": 240}},
  "programs": {"0": "clean", "1": "broadcast-speech"},
  "clock": true
}
```

CC numbers and program numbers are MIDI values 0–127. Supported continuous targets are `tempoBpm`, `voiceIsolationIntensity`, `autoTuneSpeed`, `deEsserIntensity`, `autoLevelRatio`, `spaceMix`, `longDelayMix`, `harmonyMix`, `fxChorus` and `fxTube`; each CC scales its 0–127 value across the inclusive `min`/`max` range. Use 40–240 for tempo and 0–1 otherwise. Switches such as `autoTune` and `deEsser` toggle at 0.5. Program values are preset keys. `clock: true` estimates tempo from MIDI clock ticks at 24 PPQN, sends only values from 40 to 240 BPM, and forgets the clock after 2.5 seconds without ticks. Invoke, for example, `mic-effects-midi --port 20:0 --mapping ./midi-map.json`.
