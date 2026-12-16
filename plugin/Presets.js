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

// Compact recipes keep related voices together. Each patch is independently
// addressable and runs on the singer's input, with no samples or voice models.
function series(artist, speed, rows) {
  for (var i = 0; i < rows.length; i++) {
    var row = rows[i]
    var key = row[0].toLowerCase().replace(/[^a-z0-9]+/g, '-')
    mic.push(tone(key, row[0], artist, row[1], Object.assign({autoTuneSpeed:speed}, row[2])))
  }
}
function wash(mix, decay, tone) { return {space:'hall', spaceMix:mix, spaceDecay:decay, spaceTone:tone} }
function dub(mix) { return {doubler:true, doublerMix:mix} }
function echo(mix, time, feedback) { return {longDelay:true, longDelayMix:mix, longDelayTime:time, longDelayFeedback:feedback} }
function grit(mix) { return {tape:true, tapeMix:mix} }
function stack(interval, mix) { return {harmony:true, harmonyInterval1:interval, harmonyMix:mix} }
function layer() { var p = {}; for (var i=0; i<arguments.length; ++i) Object.assign(p, arguments[i]); return p }
series('Travis Scott', .99, [
  ['Astro Bounce','Bright rhythmic double', layer(dub(.41),echo(.24,.25,.38),{enhanceExciter:true})],
  ['Desert Mirage','Slow psychedelic wash',layer(wash(.49,.86,.26),echo(.28,.65,.42),{formant:-1.5})],
  ['Industrial Heaven','Gritty upper octave',layer(stack(12,.21),grit(.65),wash(.33,.78,.36))]
])
series('Drake', .46, [
  ['Toronto Winter','Dark R&B harmonies',layer(stack(3,.19),wash(.25,.64,.21),{naturalTune:.45})],
  ['Champagne','Present dry rap', {autoLevelRatio:.62,autoTuneAmount:.42,enhance:true,enhanceAmount:.27}],
  ['Voicemail','Filtered intimate slap',{eqPreset:'oldradio',slapDelay:true,slapDelayMix:.16,autoTuneAmount:.33}]
])
series('Yeat', 1, [
  ['Alien Language','Raised resonances',layer({formant:5,ringMod:true,ringModMix:.09},dub(.22))],
  ['Dystopia','Dark industrial space',layer({formant:-3},grit(.77),wash(.29,.71,.14))],
  ['Rage Signal','Compressed ad-libs',layer({autoLevelRatio:.83,megaphone:true,megaphoneMix:.24},echo(.24,.16,.45))]
])
series('Future', .92, [
  ['Purple Rain','Low hazy melody',layer({formant:-1.6},grit(.3),wash(.24,.69,.27))],
  ['Toxic','Dry saturated double',layer(dub(.19),grit(.58),{autoTuneSpeed:1})],
  ['Midnight Slur','Sliding dark echoes',layer(echo(.29,.51,.48),{autoTuneSpeed:.64,longDelayTone:.19,autoTuneHumanize:.29})]
])
series('Playboi Carti', .96, [
  ['Vamp','Grainy wide ad-lib',layer({formant:2.4},grit(.66),dub(.37))],
  ['Baby Voice','Raised pitch and formants',{pitch:4,formant:6,space:'room',spaceMix:.14}],
  ['Deep Rage','Dropped aggressive lead',layer({pitch:-4,formant:-5},grit(.72))]
])
series('Don Toliver', .71, [
  ['Candy Paint','Glossy upper third',layer(stack(3,.21),{formant:1.2,enhanceExciter:true})],
  ['Floating','Gentle suspended fifth',layer(stack(7,.12),wash(.34,.76,.6),{autoTuneHumanize:.35})],
  ['Neon Highway','Echoing head voice',layer(dub(.24),echo(.23,.42,.34),{formant:1.8})]
])
series('Lil Uzi Vert', .95, [
  ['Eternal','Bright melodic lock',layer(dub(.2),{enhanceExciter:true,formant:.8})],
  ['Hyperpop','High octave sparkle',layer(stack(12,.24),{formant:2,autoTuneScale:'major'})],
  ['Pink Galaxy','Shining vocal layers',layer(stack(4,.21),wash(.35,.7,.87),echo(.12,.23,.31))]
])
series('Ken Carson', 1, [
  ['Overdrive','Rough close lead',layer(grit(.86),{autoLevelRatio:.72,formant:-.9})],
  ['Chaos','Saturated ad-lib stack',layer(stack(7,.23),grit(.74),{slapDelay:true,slapDelayMix:.3})],
  ['Glitch','Digital sideband echo',layer({ringMod:true,ringModMix:.18},echo(.2,.14,.25))]
])
series('Destroy Lonely', .86, [
  ['Nocturnal','Low wide vocal',layer({formant:-2.3},dub(.34),wash(.17,.48,.18))],
  ['Runway','Short filtered double',layer(dub(.21),echo(.16,.19,.22),{longDelayTone:.17})],
  ['Blackout','Dark room growl',layer(grit(.55),{pitch:-2,formant:-3,space:'room',spaceMix:.32})]
])
series('T-Pain', 1, [
  ['Hard Lock','Bare instant snap',{autoTuneScale:'pentatonic',autoTuneAmount:1}],
  ['Robotic Love','Synthetic major stack',layer(stack(4,.28),{autoTuneScale:'major',harmonyMix2:.15,vocoder:true,vocoderMix:.19})],
  ['Club Mode','Tight slap and gloss',layer(dub(.28),{slapDelay:true,slapDelayMix:.2,enhanceExciter:true})]
])
series('Kanye West', .98, [
  ['Heartbreak','Exposed emotional lead',layer(wash(.21,.58,.39),{autoTuneVibrato:.09})],
  ['Digital Choir','Harmonized vocoder',layer(stack(3,.2),{harmonyMix2:.19,vocoder:true,vocoderMix:.52})],
  ['Industrial','Broken speaker',layer({megaphone:true,megaphoneMix:.43},grit(.82))]
])
series('The Weeknd', .56, [
  ['After Dark','Silky dark trails',layer(echo(.18,.47,.39),wash(.27,.75,.28),{formantPreserve:.76})],
  ['Neon Lights','Bright retro slap',layer(dub(.26),{enhanceExciter:true,slapDelay:true,slapDelayMix:.27})],
  ['Velvet Sky','High airy octave',layer(stack(12,.13),wash(.34,.74,.71),{formant:1})]
])
series('Post Malone', .43, [
  ['Sunflower Glow','Soft major harmony',layer(stack(4,.13),{autoTuneScale:'major',autoTuneHumanize:.47})],
  ['Cigarette Smoke','Warm textured rasp',layer(grit(.49),{formant:-.8,autoTuneVibrato:.6})],
  ['Golden','Open melodic double',layer(dub(.23),wash(.19,.55,.68),{naturalTune:.68})]
])
series('Frank Ocean', .47, [
  ['Duality','Parallel low register',{pitch:-5,formant:-3,pitchMix:.37}],
  ['Pink Tape','Soft varispeed colour',layer(grit(.31),{pitch:2,formant:2.5,autoTuneAmount:.55})],
  ['Blonde Air','Breathy subtle hall',layer(wash(.26,.77,.74),{naturalTune:.72,noiseGate:false,autoTuneAmount:.37})]
])
series('Juice WRLD', .81, [
  ['Lucid','Clear melodic wash',layer(dub(.17),wash(.22,.66,.55))],
  ['Melancholy','Minor third and trails',layer(stack(3,.19),echo(.19,.38,.41))],
  ['Freestyle','Close fast lead',{autoTuneSpeed:.92,autoTuneHumanize:.18,slapDelay:true,slapDelayMix:.09}]
])
series('Young Thug', .85, [
  ['Elastic','Expressive upper formant',{formant:2.7,autoTuneVibrato:.41}],
  ['Slime','Gritty nasal double',layer({formant:1.9},grit(.44),dub(.27))],
  ['Warped','Pitch-split echo',layer({pitch:-3,formant:3,pitchMix:.61},echo(.17,.31,.25))]
])
series('Quavo', .94, [
  ['Triplet','Short repeated echoes',echo(.2,.17,.37)],
  ['Adlib King','Upper ad-lib reply',layer(stack(7,.26),echo(.27,.32,.35))],
  ['Ice','Glossy tight double',layer({enhanceExciter:true,enhanceExciterAmount:.48},dub(.31))]
])
series('Lil Wayne', .98, [
  ['Martian','Tight metallic lead',layer({ringMod:true,ringModMix:.08,formant:1.7},grit(.39))],
  ['Rebirth','Distorted open space',layer(grit(.83),wash(.25,.51,.52))],
  ['Alien Radio','Thin tuned speaker',{eqPreset:'oldradio',megaphone:true,megaphoneMix:.25,formant:2.1}]
])
series('100 gecs', 1, [
  ['Hyperdrive','Bright high register',layer({pitch:5,formant:5,autoTuneScale:'major'},grit(.51))],
  ['Crush','Crushed telephone',layer({megaphone:true,megaphoneMix:.53,ringMod:true,ringModMix:.12},grit(.63))],
  ['Digital Candy','Sweet fast echo',layer(stack(12,.24),echo(.22,.11,.43),{formant:3})]
])
series('Daft Punk', 1, [
  ['Robot Love','Full synthetic carrier',{vocoder:true,vocoderMix:.94,autoTuneScale:'major'}],
  ['Chrome','Metallic double',layer({vocoder:true,vocoderMix:.71,ringMod:true,ringModMix:.11},dub(.24))],
  ['Human Machine','Parallel robot harmony',layer({vocoder:true,vocoderMix:.47},stack(7,.2),wash(.15,.51,.46))]
])
series('Bon Iver', .72, [
  ['Fracture','Split third and fifth',layer(stack(3,.26),{harmonyMix2:.28,formantPreserve:.5})],
  ['Winter Choir','Distant octave choir',layer(stack(7,.21),{harmonyInterval2:12,harmonyMix2:.16},wash(.42,.85,.47))],
  ['Glass','Delicate harmonizer',layer(stack(4,.17),{autoTuneHumanize:.48,autoTuneScale:'major'},echo(.14,.31,.28))]
])

// Additional sends use the same public knobs available in the rack.
var sends = {
  'astro-bounce':{delaySync:'dottedEighth',tempoBpm:144,spaceDuckAmount:.54},
  'desert-mirage':{spaceReverseAmount:.18,fxPhaser:.32},
  'industrial-heaven':{fxSoftClip:.21,spaceShimmerAmount:.16},
  'toronto-winter':{spaceDuckAmount:.6,fxMicropitch:.21},
  'alien-language':{fxFlanger:.27,tuneMode:6,tuneVibrato:.21},
  'rage-signal':{fxHardClip:.17,fxBitcrush:.32},
  'midnight-slur':{spaceFilteredEchoAmount:.21,spaceDuckAmount:.51},
  'deep-rage':{fxTube:.24,fxTape:.12},
  'floating':{tuneMode:3,spaceShimmerAmount:.18},
  'candy-paint':{fxChorus:.29}, 'neon-highway':{delaySync:'quarter',tempoBpm:138},
  'glitch':{spaceGranularAmount:.26,fxBitcrush:.46}, 'overdrive':{fxTransistor:.21},
  'hard-lock':{tuneMode:5}, 'robotic-love':{fxTalkbox:.27},
  'digital-choir':{harmonyMode:'chord',harmonyMix3:.14,harmonyMix4:.09},
  'after-dark':{fxChorus:.2,spaceDuckAmount:.63}, 'sunflower-glow':{tuneMode:1},
  'triplet':{delaySync:'triplet',tempoBpm:130}, 'crush':{fxBitcrush:.63},
  'hyperdrive':{fxWavefold:.13}, 'human-machine':{fxTalkbox:.36},
  'winter-choir':{harmonyInterval3:-12,harmonyMix3:.15,harmonyDelay3:23,harmonyDelay1:12,harmonyDelay2:31},
  'glass':{spaceReverseAmount:.14,fxRotary:.19}
}
for (var p of mic) if (sends[p.key]) Object.assign(p.set,sends[p.key])
