.pragma library

// Presets live beside the microphone panel so the console UI and the original
// panel expose the same sound, rather than maintaining two divergent lists.
var eq = [
  { key: "studio", label: "Studio Smooth", bands: [
    { type: "highpass", freq: 85, gain: 0, q: 0.707 },
    { type: "lowshelf", freq: 150, gain: 1.5, q: 0.707 },
    { type: "bell", freq: 330, gain: -4, q: 0.85 },
    { type: "bell", freq: 3100, gain: 3.5, q: 0.85 },
    { type: "bell", freq: 4800, gain: -2, q: 2.3 },
    { type: "highshelf", freq: 7200, gain: 4, q: 0.707 }
  ] },
  { key: "flat", label: "Flat", bands: [] },
  { key: "warm", label: "Warm", bands: [{ type: "lowshelf", freq: 250, gain: 4, q: 0.707 }, { type: "highshelf", freq: 6000, gain: -3, q: 0.707 }] },
  { key: "bright", label: "Bright", bands: [{ type: "lowshelf", freq: 150, gain: -2, q: 0.707 }, { type: "highshelf", freq: 4000, gain: 5, q: 0.707 }] },
  { key: "clarity", label: "Clarity", bands: [{ type: "lowshelf", freq: 180, gain: -3, q: 0.707 }, { type: "bell", freq: 700, gain: -3, q: 1.2 }, { type: "bell", freq: 3000, gain: 5, q: 1.1 }] },
  { key: "podcast", label: "Podcast", bands: [{ type: "lowshelf", freq: 120, gain: 3, q: 0.707 }, { type: "bell", freq: 2600, gain: 4, q: 1.0 }, { type: "highshelf", freq: 7500, gain: -3, q: 0.707 }] },
  { key: "telephone", label: "Telephone", bands: [{ type: "highpass", freq: 400, gain: 0, q: 0.8 }, { type: "lowpass", freq: 3200, gain: 0, q: 0.8 }, { type: "bell", freq: 1800, gain: 4, q: 1.0 }] },
  { key: "broadcast", label: "Broadcast Voice", bands: [{ type: "highpass", freq: 80, gain: 0, q: 0.707 }, { type: "bell", freq: 200, gain: -3, q: 1.0 }, { type: "bell", freq: 3000, gain: 4, q: 1.2 }, { type: "highshelf", freq: 8000, gain: 2, q: 0.707 }] },
  { key: "radio", label: "Radio Presence", bands: [{ type: "highpass", freq: 100, gain: 0, q: 0.707 }, { type: "bell", freq: 250, gain: -4, q: 1.2 }, { type: "bell", freq: 2000, gain: 5, q: 1.0 }, { type: "highshelf", freq: 6000, gain: 3, q: 0.707 }] },
  { key: "deep", label: "Deep Voice", bands: [{ type: "lowshelf", freq: 100, gain: 5, q: 0.707 }, { type: "bell", freq: 500, gain: -3, q: 1.2 }, { type: "bell", freq: 2500, gain: 2, q: 1.0 }] },
  { key: "intimate", label: "Intimate", bands: [{ type: "lowshelf", freq: 200, gain: 4, q: 0.707 }, { type: "bell", freq: 3000, gain: -2, q: 1.5 }, { type: "highshelf", freq: 8000, gain: 2, q: 0.707 }] },
  { key: "air", label: "Vocal Air", bands: [{ type: "highshelf", freq: 12000, gain: 4, q: 0.707 }] },
  { key: "tunedtrap", label: "Tuned Trap Vocal", bands: [{ type: "highpass", freq: 85, gain: 0, q: 0.707 }, { type: "bell", freq: 260, gain: -3, q: 1.2 }, { type: "bell", freq: 750, gain: -2, q: 1.3 }, { type: "bell", freq: 3500, gain: 3, q: 1.0 }, { type: "highshelf", freq: 11000, gain: 3, q: 0.707 }] },
  { key: "mudcut", label: "Mud Cut", bands: [{ type: "highpass", freq: 90, gain: 0, q: 0.707 }, { type: "bell", freq: 220, gain: -5, q: 1.4 }] },
  { key: "boxy", label: "Boxy Fix", bands: [{ type: "bell", freq: 350, gain: -5, q: 2.0 }, { type: "bell", freq: 500, gain: -3, q: 1.5 }] },
  { key: "nasal", label: "Nasal Fix", bands: [{ type: "bell", freq: 1000, gain: -4, q: 3.0 }] },
  { key: "harsh", label: "Harsh Tame", bands: [{ type: "bell", freq: 3200, gain: -4, q: 2.5 }, { type: "highshelf", freq: 9000, gain: -2, q: 0.707 }] },
  { key: "sibilance", label: "Sibilance Tame", bands: [{ type: "bell", freq: 7000, gain: -5, q: 3.5 }] },
  { key: "rumble", label: "Rumble Kill", bands: [{ type: "highpass", freq: 120, gain: 0, q: 0.707 }] },
  { key: "plosive", label: "Plosive Guard", bands: [{ type: "highpass", freq: 110, gain: 0, q: 0.9 }, { type: "bell", freq: 180, gain: -3, q: 1.4 }] },
  { key: "thinmic", label: "Thin Mic Fix", bands: [{ type: "lowshelf", freq: 150, gain: 5, q: 0.707 }, { type: "bell", freq: 4000, gain: 2, q: 1.0 }] },
  { key: "darkmic", label: "Dark Mic Fix", bands: [{ type: "bell", freq: 2500, gain: 3, q: 1.0 }, { type: "highshelf", freq: 5000, gain: 5, q: 0.707 }] },
  { key: "closemic", label: "Close Mic", bands: [{ type: "bell", freq: 200, gain: -4, q: 1.0 }, { type: "bell", freq: 5000, gain: 2, q: 1.2 }] },
  { key: "roomtame", label: "Room Tame", bands: [{ type: "bell", freq: 160, gain: -3, q: 1.2 }, { type: "bell", freq: 400, gain: -3, q: 1.5 }] },
  { key: "megaphone", label: "Megaphone", bands: [{ type: "highpass", freq: 600, gain: 0, q: 0.9 }, { type: "lowpass", freq: 3600, gain: 0, q: 0.9 }, { type: "bell", freq: 2000, gain: 5, q: 1.2 }] },
  { key: "oldradio", label: "Old Radio", bands: [{ type: "highpass", freq: 300, gain: 0, q: 0.8 }, { type: "lowpass", freq: 4000, gain: 0, q: 0.8 }, { type: "bell", freq: 1000, gain: 6, q: 1.5 }] },
  { key: "lofi", label: "Lo-Fi", bands: [{ type: "highpass", freq: 250, gain: 0, q: 0.8 }, { type: "lowpass", freq: 5500, gain: 0, q: 0.8 }, { type: "bell", freq: 900, gain: 4, q: 1.2 }] }
]

function studio(vocal) {
  var s = {
    studioMode: true, highPass: false, voiceIsolation: true, voiceIsolationIntensity: 0.965,
    eqPreset: "studio", autoLevel: true, autoLevelRatio: 0.375, autoLevelThreshold: 0.79162,
    // -25 dB after the compressor's 17 dB of make-up = -42 dB before it.
    noiseGate: true, noiseGateIntensity: 35 / 45, deEsser: true, deEsserIntensity: 0.5,
    limiter: true, limiterBoost: 1.1 / 18, limiterCeiling: 10 / 12,
    chain: ["nr", "eq", "comp", "gate", "deess", "pitch", "fx", "verb", "hum", "hpf", "enhance", "limit"]
  }
  if (vocal) {
    s.autoTune = true; s.autoTuneAmount = 1; s.autoTuneSpeed = 0.98; s.autoTuneScale = "minor"
    s.doubler = true; s.doublerMix = 0.29
    s.tape = true; s.tapeMix = 0.18
    s.longDelay = true; s.longDelayMix = 0.22; s.longDelayFeedback = 0.38; s.longDelayTone = 0.36
    s.space = "hall"; s.spaceSize = 0.72; s.spaceDecay = 0.68; s.spaceMix = 0.43
    s.spacePreDelay = 0.26; s.spaceLowCut = 0.24; s.spaceTone = 0.44
  }
  return s
}

// Original effects chains, not voice models. Keep the singer's selected key.
function tone(key, label, style, description, patch) {
  return { key: key, label: label, group: style ? 'Music' : 'Studio', style: style,
           description: description, set: Object.assign(studio(false), style ? {
             autoTune: true, autoTuneScale: 'minor', voiceIsolationIntensity: 0.68,
             noiseGateIntensity: 0.58, spaceLowCut: 0.32
           } : {}, patch) }
}

var mic = [
  tone('orbit-lead', 'Orbit Lead', 'Travis Scott', 'Wide hard lock', {
    autoTuneSpeed: 1, doubler: true, doublerMix: 0.34, tape: true, tapeMix: 0.22,
    space: 'hall', spaceMix: 0.32, spaceTone: 0.32, spaceDecay: 0.74,
    longDelay: true, longDelayMix: 0.24, longDelayTime: 0.36, longDelayFeedback: 0.43 }),
  tone('violet-haze', 'Violet Haze', 'Travis Scott', 'Airy fifth', {
    autoTuneSpeed: 0.83, harmony: true, harmonyInterval1: 7, harmonyMix: 0.17,
    space: 'cathedral', spaceSize: 0.86, spaceMix: 0.46, spaceDecay: 0.79, spacePreDelay: 0.24 }),
  tone('launch-code', 'Launch Code', 'Travis Scott', 'Low echo', {
    autoTuneSpeed: 0.96, formant: -2, pitch: -5, pitchMix: 0.74,
    longDelay: true, longDelayTime: 0.52, longDelayFeedback: 0.51, longDelayMix: 0.32 }),
  tone('after-hours', 'After Hours', 'Drake', 'Soft lead', {
    autoTuneSpeed: 0.34, autoTuneAmount: 0.62, naturalTune: 0.72, formantPreserve: 0.8,
    autoTuneHumanize: 0.45, space: 'room', spaceMix: 0.09, spaceSize: 0.22 }),
  tone('rain-glass', 'Rain Glass', 'Drake', 'Dark double', {
    autoTuneSpeed: 0.53, naturalTune: 0.46, formantPreserve: 0.7, doubler: true, doublerMix: 0.16,
    longDelay: true, longDelayTone: 0.24, longDelayMix: 0.16, space: 'hall', spaceMix: 0.18 }),
  tone('night-note', 'Night Note', 'Drake', 'Tape slapback', {
    autoTuneSpeed: 0.42, autoTuneAmount: 0.73, autoTuneHumanize: 0.55, naturalTune: 0.5,
    tape: true, tapeMix: 0.25, slapDelay: true, slapDelayMix: 0.12, slapDelayTime: 0.25 }),
  tone('redline', 'Redline', 'Yeat', 'Bright saturation', {
    autoTuneSpeed: 1, formant: 1.5, tape: true, tapeMix: 0.48, doubler: true, doublerMix: 0.36,
    enhanceExciter: true, enhanceExciterAmount: 0.32 }),
  tone('sub-shift', 'Sub Shift', 'Yeat', 'Low octave', {
    autoTuneSpeed: 0.99, formant: -3, pitch: -12, pitchMix: 0.38,
    tape: true, tapeMix: 0.39, space: 'room', spaceMix: 0.14 }),
  tone('ion-stack', 'Ion Stack', 'Yeat', 'Metallic stack', {
    autoTuneSpeed: 1, harmony: true, harmonyInterval1: 7, harmonyInterval2: 12,
    harmonyMix: 0.17, harmonyMix2: 0.22, ringMod: true, ringModMix: 0.08, slapDelay: true, slapDelayMix: 0.19 }),
  tone('booth', 'Dry Booth', '', 'Natural, lightly compressed narration', {
    autoLevelRatio: 0.2, voiceIsolationIntensity: 0.58, noiseGate: false, deEsserIntensity: 0.34 }),
  tone('velvet-radio', 'Velvet Radio', '', 'Warm broadcast voice with controlled lows', {
    autoLevelRatio: 0.48, deEsserIntensity: 0.62, enhance: true, enhanceAmount: 0.24, enhanceDePlosive: true }),
  { key: 'pocket-fm', label: 'Pocket FM', group: 'Fun', description: 'A small, worn-out radio speaker',
    set: { eqPreset: 'lofi', tape: true, tapeMix: 0.56, megaphone: true, megaphoneMix: 0.35, limiter: true } },
  { key: 'moon-mouse', label: 'Moon Mouse', group: 'Fun', description: 'Tiny pitched-up voice in a big room',
    set: { pitch: 7, formant: 3, space: 'hall', spaceMix: 0.28, slapDelay: true, slapDelayMix: 0.16, limiter: true } },

  { key: "broadcast-speech", group: "Studio", label: "Broadcast", set: { highPass: true, eqPreset: "broadcast", autoLevel: true, autoLevelRatio: 0.55, autoLevelThreshold: 0.58, deEsser: true, enhance: true, enhanceAmount: 0.42 } },
  { key: "crystal-speech", group: "Studio", label: "Crystal", set: { highPass: true, eqPreset: "clarity", autoLevel: true, autoLevelRatio: 0.48, autoLevelThreshold: 0.54, deEsser: true, deEsserIntensity: 0.42, enhance: true, enhanceAmount: 0.3 } },
  { key: "late-night", group: "Studio", label: "Late Night", set: { highPass: true, eqPreset: "warm", autoLevel: true, autoLevelRatio: 0.68, autoLevelThreshold: 0.67, noiseGate: true, noiseGateIntensity: 0.48, deEsser: true, enhance: true, enhanceAmount: 0.58 } },
  { key: "clean", group: "Utility", label: "Clean", set: { voiceIsolation: false, noiseGate: false, autoLevel: false, deEsser: false, humFilter: false, highPass: true, eqPreset: "flat", voice: "none", space: "none", autoTune: false, pitch: 0, formant: 0 } },
  { key: "voice", group: "Utility", label: "Voice", set: { voiceIsolation: true, voiceIsolationIntensity: 0.6, noiseGate: false, autoLevel: false, deEsser: false, humFilter: false, highPass: true, eqPreset: "flat", voice: "none", space: "none", autoTune: false, pitch: 0, formant: 0 } },
  { key: "meeting", group: "Utility", label: "Meeting", set: { voiceIsolation: true, voiceIsolationIntensity: 0.7, noiseGate: true, noiseGateIntensity: 0.55, autoLevel: true, autoLevelIntensity: 0.6, autoLevelRatio: 0.6, autoLevelThreshold: 0.6, deEsser: true, deEsserIntensity: 0.5, humFilter: false, highPass: true, eqPreset: "clarity", voice: "none", space: "none", autoTune: false, pitch: 0, formant: 0 } },
  { key: "studio-smooth", group: "Studio", label: "Studio Smooth", set: studio(false) },
  { key: "night-flight", group: "Music", label: "Night Flight", set: studio(true) },
  { key: "podcast", group: "Studio", label: "Podcast", set: { voiceIsolation: true, voiceIsolationIntensity: 0.4, noiseGate: false, autoLevel: true, autoLevelIntensity: 0.5, autoLevelRatio: 0.5, autoLevelThreshold: 0.5, deEsser: true, deEsserIntensity: 0.6, humFilter: false, highPass: true, eqPreset: "podcast", voice: "none", space: "none", autoTune: false, pitch: 0, formant: 0 } },
  { key: "tunedtrap", group: "Music", label: "Tuned Trap", set: { voiceIsolation: false, noiseGate: false, autoLevel: true, autoLevelIntensity: 0.70, autoLevelRatio: 0.70, autoLevelThreshold: 0.70, compMix: 0.90, glueComp: true, glueCompIntensity: 0.42, deEsser: true, deEsserIntensity: 0.65, humFilter: false, highPass: true, eqPreset: "tunedtrap", chain: ["hpf", "nr", "gate", "deess", "pitch", "comp", "eq", "fx", "verb", "hum", "enhance", "limit"], voice: "none", tape: true, tapeMix: 0.25, ringMod: false, megaphone: false, space: "hall", spaceSize: 0.58, spaceDecay: 0.68, spaceTone: 0.42, spacePreDelay: 0.20, spaceDiffusion: 0.72, spaceLowCut: 0.20, spaceModRate: 0.30, spaceModDepth: 0.06, spaceMix: 0.78, autoTune: true, autoTuneSpeed: 0.92, autoTuneAmount: 0.92, autoTuneScale: "minor", pitch: 0, formant: 0, doubler: true, doublerMix: 0.26, pitchMix: 1.0 } }
  ,{ key: "neon", group: "Music", label: "Neon", set: { autoTune: true, autoTuneSpeed: 0.92, autoTuneScale: "minor", eqPreset: "bright", ringMod: true, ringModMix: 0.12, space: "echo", spaceMix: 0.35, longDelay: true, longDelayMix: 0.24, longDelayFeedback: 0.28 } }
  ,{ key: "dreamscape", group: "Music", label: "Dreamscape", set: { autoTune: true, autoTuneSpeed: 0.35, autoTuneScale: "major", doubler: true, doublerMix: 0.28, space: "hall", spaceSize: 0.8, spaceDecay: 0.82, spaceMix: 0.48, longDelay: true, longDelayMix: 0.24 } }
  ,{ key: "chorus-angel", group: "Music", label: "Chorus Angel", set: { autoTune: true, autoTuneSpeed: 0.3, autoTuneScale: "major", harmony: true, harmonyInterval1: 4, harmonyInterval2: 7, harmonyMix: 0.22, harmonyMix2: 0.16, space: "hall", spaceMix: 0.32 } }
  ,{ key: "octave-stack", group: "Music", label: "Octave Stack", set: { autoTune: true, autoTuneSpeed: 0.55, autoTuneScale: "minor", harmony: true, harmonyInterval1: 3, harmonyInterval2: 12, harmonyMix: 0.25, harmonyMix2: 0.18, doubler: true, doublerMix: 0.24 } }
  ,{ key: "dream-duet", group: "Music", label: "Dream Duet", set: { autoTune: true, autoTuneSpeed: 0.22, naturalTune: 0.55, formantPreserve: 0.65, autoTuneScale: "major", harmony: true, harmonyInterval1: 5, harmonyInterval2: 9, harmonyMix: 0.18, harmonyMix2: 0.2, space: "hall", spaceDecay: 0.78, spaceMix: 0.4, longDelay: true, longDelayMix: 0.2 } }
  ,{ key: "dark-matter", group: "Fun", label: "Dark Matter", set: { autoTune: true, autoTuneSpeed: 0.55, autoTuneScale: "minor", pitch: -5, formant: -2, tape: true, tapeMix: 0.35, space: "cathedral", spaceDecay: 0.8, spaceMix: 0.42 } }
  ,{ key: "telephone", group: "Fun", label: "Telephone", set: { eqPreset: "telephone", autoTune: false, space: "none" } }
  ,{ key: "intercom", group: "Fun", label: "Intercom", set: { eqPreset: "oldradio", megaphone: true, megaphoneMix: 0.3, autoTune: false, space: "none" } }
  ,{ key: "vocoder", group: "Fun", label: "Vocoder", set: { vocoder: true, vocoderMix: 0.8, autoTune: true, autoTuneSpeed: 1, autoTuneScale: "chromatic", pitch: 0, formant: -3, ringMod: true, ringModMix: 0.22, space: "none" } },
  { key: "direct", group: "Utility", label: "Direct", set: { enabled: true, studioMode: false, voiceIsolation: false, nrAlgorithm: "off", noiseGate: false, autoLevel: false, deEsser: false, highPass: false, humFilter: false, limiter: false, eqPreset: "flat", eq: [], voice: "none", space: "none", autoTune: false, pitch: 0, formant: 0, doubler: false, slapDelay: false, longDelay: false, tape: false, ringMod: false, megaphone: false } },
  { key: "low-latency", group: "Utility", label: "Low Latency", set: { enabled: true, studioMode: false, voiceIsolation: false, nrAlgorithm: "off", noiseGate: false, autoLevel: true, autoLevelThreshold: 0.4, autoLevelRatio: 0.25, deEsser: true, highPass: true, humFilter: false, limiter: false, eqPreset: "flat", eq: [], voice: "none", space: "none", autoTune: false, pitch: 0, formant: 0, doubler: false, slapDelay: false, longDelay: false, tape: false, ringMod: false, megaphone: false, chain: ["hpf", "hum", "gate", "comp", "deess", "eq", "fx", "verb", "pitch", "nr", "enhance", "limit"] } },
  { key: "balanced", group: "Utility", label: "Balanced", set: { enabled: true, studioMode: true, voiceIsolation: true, nrAlgorithm: "rnnoise", voiceIsolationIntensity: 0.72, noiseGate: false, autoLevel: true, autoLevelRatio: 0.48, autoLevelThreshold: 0.58, deEsser: false, highPass: true, humFilter: false, limiter: false, eqPreset: "studio", eq: eq[0].bands, voice: "none", space: "none", autoTune: false, pitch: 0, formant: 0, doubler: false, slapDelay: false, longDelay: false, tape: false, ringMod: false, megaphone: false, chain: ["hpf", "nr", "comp", "eq", "hum", "gate", "deess", "pitch", "fx", "verb", "enhance", "limit"] } }
]
