import QtQuick
import QtQuick.Controls
import Qt.labs.settings
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Presets.js" as Presets
import "PresetState.js" as PresetState
import "NoiseReduction.js" as NoiseReduction

// Bar icon + popup for Microphone Effects, drawn as a rack
// of console units rather than a settings list.
//
// The shape of it: the source, the meters and mute/monitor/level are pinned at
// the top and never scroll, because those are what a call needs. Under them a
// rail of stage modules is both the status display (a lit LED means engaged)
// and the selector, and only the stage you pick opens below it. Ten stages and
// their controls therefore cost the height of one stage, not the whole rack.
Panel {
  id: root
  moduleName: "whoiscalebbrown.mic-effects"
  ipcTarget: "whoiscalebbrown.mic-effects"

  readonly property var hosted: bar && bar.shell && typeof bar.shell.serviceFor === "function"
                               ? bar.shell.serviceFor(moduleName) : null
  Loader {
    id: bridge
    active: !root.hosted
    sourceComponent: Component { Service { passive: true } }
  }
  readonly property var svc: hosted || bridge.item
  readonly property var m: svc ? svc.settings : ({})
  readonly property bool connected: svc ? svc.connected : false
  readonly property bool muted: svc ? svc.muted : false
  readonly property bool live: svc ? (svc.active && !muted) : false
  readonly property bool alwaysShow: setting("alwaysShow", true)

  // The bar lays widgets out by their implicit size. Without these the item is
  // zero-wide and the icon is allocated no space at all — present, bound, and
  // invisible.
  visible: alwaysShow || muted || live
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // A click outside dismisses, like every other bar popup.
  function close() { controller.hide() }
  function userClose() { controller.hide() }
  function toggle() { opened ? userClose() : open() }
  function pitchNote(hz) {
    if (!(hz > 0)) return "—"
    var names = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]
    return names[((Math.round(69 + 12 * Math.log(hz / 440) / Math.LN2) % 12) + 12) % 12]
  }

  // ---- palette -----------------------------------------------------------
  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property color dim: Qt.darker(fg, 1.45)
  readonly property color eng: Qt.darker(fg, 1.9)      // engraved caps: quieter than dim
  readonly property color accent: Commons.Color.popups.border
  // Dropdowns overlap the rack below them, so their surface must be opaque
  // even when the active theme gives the main popup a translucent background.
  readonly property color menuSurface: Qt.rgba(Commons.Color.popups.background.r,
                                                Commons.Color.popups.background.g,
                                                Commons.Color.popups.background.b, 1)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property int rowH: Style.spacing.popupRowHeight
  readonly property int inset: Style.space(11)
  // This is deliberately a scale of the whole rack rather than only a wider
  // popup: audio controls need their original proportions to stay readable.
  readonly property real popupScale: 1.35

  // ---- the chain ---------------------------------------------------------
  readonly property var chain: svc ? svc.chain : []
  property string stage: "nr"             // the everyday voice unit opens first
  readonly property var stageLabels: ({
    hpf: "HPF", hum: "HUM", nr: "NR", gate: "GATE", comp: "COMP",
    deess: "DE-S", eq: "EQ", pitch: "PITCH", fx: "FX", verb: "VERB", enhance: "ENH", limit: "LIMIT"
  })
  readonly property var stageTitles: ({
    hpf: "HIGH-PASS FILTER", hum: "HUM NOTCH", nr: "NOISE REDUCTION", gate: "GATE",
    comp: "COMPRESSOR", deess: "DE-ESSER", eq: "EQ", pitch: "PITCH",
    fx: "VOICE FX", verb: "REVERB & DELAY SENDS", enhance: "ENHANCE", limit: "LIMITER / LEVEL"
  })
  function stageOn(id) {
    var s = m
    if (!s || s.enabled === false) return false
    if (id === "hpf") return !!s.highPass
    if (id === "hum") return !!s.humFilter
    if (id === "nr") return !!s.voiceIsolation && s.nrAlgorithm !== "off"
    if (id === "gate") return !!s.noiseGate
    if (id === "comp") return !!s.autoLevel
    if (id === "deess") return !!s.deEsser
    if (id === "eq") return !!(s.eq && s.eq.some(b => b.on !== false))
    if (id === "pitch") return !!(s.autoTune || s.pitch || s.formant || s.tuneThroatLength || s.doubler || s.harmony)
    if (id === "fx") return !!(s.tape || s.ringMod || s.megaphone || s.vocoder || Object.keys(s).some(k=>k.startsWith('fx') && s[k]>0))
    if (id === "verb") return !!((s.space && s.space !== "none") || s.slapDelay || s.longDelay || s.spaceShimmerAmount || s.spaceReverseAmount || s.spaceGranularAmount || s.spaceFilteredEchoAmount)
    if (id === "enhance") return !!(s.enhance || s.enhanceDynamicEq || s.enhanceDePlosive ||
        s.enhanceDeClick || s.enhanceExciter || s.enhanceRoomTail ||
        (s.enhanceBands && s.enhanceBands.eqOn && s.enhanceBands.eqOn.indexOf(true) >= 0))
    if (id === "limit") return !!(s.limiter || s.loudnessTarget || s.truePeak)
    return false
  }
  readonly property int engagedCount: {
    var n = 0
    for (var i = 0; i < chain.length; i++) if (stageOn(chain[i])) n++
    return n
  }
  property bool routingExpanded: false
  property bool advancedView: true
  property bool performanceExpanded: false
  readonly property bool neuralActive: root.stageOn("nr") && !root.svc.mic.processingFallback && (root.m.nrAlgorithm === "rnnoise" || (root.m.studioMode && root.m.nrAlgorithm !== "classic"))
  function nrSuppressionPercent(value) { return NoiseReduction.suppressionPercent(value) }
  readonly property var nrAlgorithms: [
    "auto", "classic", "rnnoise", "off"
  ].map(function(value) { return { label: NoiseReduction.algorithmLabel(value), value: value } })
  function nrAlgorithmIndex() {
    var value = String(num("nrAlgorithm", "auto"))
    for (var i = 0; i < nrAlgorithms.length; ++i) if (nrAlgorithms[i].value === value) return i
    return 0
  }
  readonly property var stageHelp: ({
    hpf: "High pass removes low frequency rumble and handling noise.",
    hum: "Hum notch attenuates mains hum at 50/60 Hz and its first harmonic.",
    nr: "Noise reduction suppresses steady background noise.",
    gate: "Gate reduces the microphone when speech is absent.",
    comp: "Compressor evens out speech level and dynamics.",
    deess: "De-esser reduces harsh sibilant energy.",
    eq: "Equalizer shapes tone with the enabled filter bands.",
    pitch: "Pitch tools tune, shift, or layer the voice.",
    fx: "Voice effects add tape, ring modulation, megaphone, or vocoder tone.",
    verb: "Reverb and delay add spatial reflections and echoes.",
    enhance: "Clean up clicks, soften room tails and shape individual bands before the next stage.",
    limit: "Limiter controls peaks and output level."
  })

  // ---- helpers -----------------------------------------------------------
  function db(v) { return (v > 0 ? "+" : "") + v.toFixed(1) }
  function dbfs(v) { return v > 0.00001 ? Math.max(-96, 20 * Math.log(v) / Math.LN10).toFixed(0) + " dB" : "−∞ dB" }
  function semis(v) { return (v > 0 ? "+" : "") + v.toFixed(1) + " st" }
  function hz(f) { return f >= 1000 ? (f / 1000).toFixed(f >= 10000 ? 0 : 2) + "k" : Math.round(f) + "" }
  function freqToPos(f) { return Math.log(Math.max(20, f) / 20) / Math.log(1000) }
  function posToFreq(p) { return 20 * Math.pow(1000, p) }
  // Mirrors of the daemon's own mappings, so a readout is the number the DSP is
  // using rather than a decoration.
  function gateThresholdDb(t) { return -60 + 45 * t }
  function compRatio(t) { return 2 + 4 * t }
  function compThresholdDb(t) { return -14 - (m.studioMode ? 34 : 18) * t }
  function retuneMs(t) { return 200 * Math.pow(0.01, t) }
  function limiterBoostDb(t) { return 18 * t }
  function limiterCeilingDb(t) { return -12 + 12 * t }
  function limiterReleaseMs(t) { return 20 + 280 * t }
  function num(key, fallback) { var v = m ? m[key] : undefined; return v === undefined ? fallback : v }
  function set(key, value) {
    if (svc) {
      if (!PresetState.equalValue(m[key], value)) rememberPresetState()
      svc.setSetting(key, value)
    }
  }
  function sourceLabel(source) {
    if (!source) return "Microphone"
    var label = String(source.description || source.name || "Microphone")
    return label.length > 28 ? label.slice(0, 27) + "…" : label
  }
  readonly property var inputOptions: {
    var options = [{ label: "System Default", value: "" }]
    var sources = svc ? svc.sources : []
    for (var i = 0; i < sources.length; i++)
      options.push({ label: sourceLabel(sources[i]), value: String(sources[i].name) })
    return options
  }
  function inputOptionIndex() {
    var wanted = svc ? svc.wantedSource : ""
    for (var i = 0; i < inputOptions.length; i++) if (inputOptions[i].value === wanted) return i
    return 0
  }
  function setFx(key, on) {
    if (!svc) return
    var patch = { voice: "none" }  // clears the pre-independent legacy selector
    patch[key] = on
    svc.setSettings(patch)
  }
  property var tuneNoteSelection: m.autoTuneNotes ? m.autoTuneNotes.slice() : []
  property string tuneKeySelection: m.autoTuneKey || "c"
  property string tuneScaleSelection: m.autoTuneScale || "chromatic"
  property bool tuneNotesPending: false
  readonly property string tuneNotesKey: JSON.stringify(m.autoTuneNotes || [])
  readonly property string tuneKeyState: m.autoTuneKey || "c"
  readonly property string tuneScaleState: m.autoTuneScale || "chromatic"
  onTuneKeyStateChanged: tuneKeySelection = tuneKeyState
  onTuneScaleStateChanged: tuneScaleSelection = tuneScaleState
  onTuneNotesKeyChanged: {
    var incoming = m.autoTuneNotes ? m.autoTuneNotes.slice() : []
    if (tuneNotesPending && JSON.stringify(incoming) !== JSON.stringify(tuneNoteSelection)) return
    tuneNoteSelection = incoming
    tuneNotesPending = false
    tuneNotesSyncTimeout.stop()
  }
  Timer {
    id: tuneNotesSyncTimeout
    interval: 1000
    onTriggered: {
      root.tuneNotesPending = false
      root.tuneNoteSelection = root.m.autoTuneNotes ? root.m.autoTuneNotes.slice() : []
    }
  }
  function tuneScaleNotes() {
    var notes = svc && svc.tuneKeyOptions.length ? svc.tuneKeyOptions : ["c","c#","d","d#","e","f","f#","g","g#","a","a#","b"]
    var scale = tuneScaleSelection
    var steps = scale === "major" ? [0,2,4,5,7,9,11]
              : scale === "minor" ? [0,2,3,5,7,8,10]
              : scale === "pentatonic" ? [0,2,4,7,9]
              : scale === "blues" ? [0,3,5,6,7,10]
              : [0,1,2,3,4,5,6,7,8,9,10,11]
    var rootIndex = notes.indexOf(tuneKeySelection)
    if (rootIndex < 0) rootIndex = 0
    var out = []
    for (var i = 0; i < steps.length; i++) out.push(notes[(rootIndex + steps[i]) % 12])
    return out
  }
  function tuneNoteInScale(note) { return tuneScaleNotes().indexOf(note) >= 0 }
  function tuneNoteAllowed(note) {
    return (tuneNoteSelection.length ? tuneNoteSelection : tuneScaleNotes()).indexOf(note) >= 0
  }
  function setTuneSelection(notes) {
    tuneNoteSelection = notes
    tuneNotesPending = true
    tuneNotesSyncTimeout.restart()
  }
  function toggleTuneNote(note) {
    if (!svc) return
    // Empty means "follow the scale". The first edit starts from that scale,
    // so clicking an outlined key removes it while clicking another adds it.
    var notes = tuneNoteSelection.length ? tuneNoteSelection.slice() : tuneScaleNotes()
    var at = notes.indexOf(note)
    if (at < 0) notes.push(note); else notes.splice(at, 1)
    setTuneSelection(notes)
    root.set("autoTuneNotes", notes)
  }
  function useTuneScale() {
    if (!svc) return
    setTuneSelection([])
    root.set("autoTuneNotes", [])
  }
  function setTuneScale(scale) {
    if (!svc) return
    tuneScaleSelection = scale
    setTuneSelection([])
    svc.setSettings({ autoTuneScale: scale, autoTuneNotes: [] })
  }
  function setTuneKey(key) {
    if (!svc) return
    tuneKeySelection = key
    setTuneSelection([])
    svc.setSettings({ autoTuneKey: key, autoTuneNotes: [] })
  }
  function spaceLabel(key) {
    if (key === "none") return "Off"
    if (key === "trap") return "Trap legacy"
    return key
  }
  function voiceLabel(key) {
    if (key === "none") return "Off"
    if (key === "tape") return "Tape"
    if (key === "ringmod") return "Ring Mod"
    return "Megaphone"
  }

  // =========================================================================
  // The console kit
  // =========================================================================

  // A rack unit: a band of the panel separated from its neighbours by a cut
  // groove — dark line below, hairline highlight under that — rather than a
  // drawn border. Alpha over whatever the theme's ground is, so it survives a
  // theme change instead of assuming a dark one.
  component RackUnit: Item {
    id: ru
    default property alias content: ruBody.data
    property real pad: Style.space(9)
    property bool last: false
    width: parent ? parent.width : 200
    implicitHeight: ruBody.implicitHeight + pad * 2 + (last ? 0 : 2)
    height: implicitHeight
    Column {
      id: ruBody
      x: root.inset
      y: ru.pad
      width: parent.width - root.inset * 2
      spacing: Style.space(6)
    }
    Rectangle {
      visible: !ru.last
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 1
      width: parent.width
      height: 1
      color: Qt.rgba(0, 0, 0, 0.75)
    }
    Rectangle {
      visible: !ru.last
      anchors.bottom: parent.bottom
      width: parent.width
      height: 1
      color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.055)
    }
  }

  // Engraved caps: the label style the whole rack is titled in.
  component Eng: SafeText {
    property real tracking: 0.2
    color: root.eng
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    // The shell's font metrics resolve caption tracking through this item,
    // so binding letterSpacing here creates a Qt feedback loop. The mono face
    // remains legible without synthetic tracking.
    font.capitalization: Font.AllUppercase
  }

  // An indicator lamp. Off is a recessed dark bead; on carries the accent and a
  // little bloom, which is what makes "what is engaged" readable at a glance.
  component Led: Rectangle {
    property bool on: false
    property color tint: root.accent
    width: Style.space(7); height: width; radius: width / 2
    color: on ? tint : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.10)
    border.width: 1
    border.color: on ? Qt.lighter(tint, 1.3) : Qt.rgba(0, 0, 0, 0.6)
    Rectangle {   // bloom
      visible: parent.on
      anchors.centerIn: parent
      width: parent.width * 2.2; height: width; radius: width / 2
      color: Qt.rgba(parent.tint.r, parent.tint.g, parent.tint.b, 0.22)
      z: -1
    }
  }

  // A stage in the rail: name, lamp, and the selected one ringed in accent.
  component StageModule: Rectangle {
    id: sm
    property string stageId: ""
    property bool selected: false
    property bool engaged: false
    signal picked()
    implicitWidth: smCol.implicitWidth + Style.space(14)
    implicitHeight: smCol.implicitHeight + Style.space(10)
    color: selected ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
                    : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.045)
    border.width: 1
    border.color: selected ? root.accent : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.13)
    Rectangle {   // top hairline: the lit edge of a raised block
      anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
      anchors.margins: 1
      height: 1
      color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.07)
    }
    Column {
      id: smCol
      anchors.centerIn: parent
      spacing: Style.space(3)
      Eng {
        text: root.stageLabels[sm.stageId] || sm.stageId
        tracking: 0.1
        color: sm.selected ? root.fg : root.dim
        anchors.horizontalCenter: parent.horizontalCenter
      }
      Led {
        on: sm.engaged
        anchors.horizontalCenter: parent.horizontalCenter
      }
    }
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      hoverEnabled: true
      onClicked: sm.picked()
      ToolTip.visible: containsMouse
      ToolTip.text: root.stageHelp[sm.stageId] || "Microphone processing stage."
      ToolTip.delay: 450
    }
  }

  // Segmented level meter. Segments rather than a bar because a console meter
  // reads as a count of lit cells, and because it makes the top of the scale
  // legible without a number next to it.
  component SegMeter: Row {
    id: meter
    property real level: 0
    property int cells: 18
    spacing: 1
    Repeater {
      model: meter.cells
      delegate: Rectangle {
        required property int index
        readonly property real at: (index + 1) / meter.cells
        readonly property bool lit: meter.level >= at
        width: Style.space(6); height: Style.space(9)
        color: !lit ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.09)
             : at > 0.88 ? "#de9562"
             : at > 0.66 ? "#c89674"
             : "#e2b969"
        Behavior on color { ColorAnimation { duration: Style.duration(55) } }
      }
    }
  }

  // ---- presets ----------------------------------------------------------
  readonly property var eqPresets: svc && svc.catalog ? svc.catalog.eq : Presets.eq
  readonly property var micPresets: svc && svc.catalog ? svc.catalog.mic : Presets.mic
  // Meter updates replace the service's state object several times per second.
  // Keep the library model stable unless the saved presets actually change.
  readonly property string userPresetsKey: JSON.stringify(svc ? svc.userPresets : [])
  readonly property var channelPresets: {
    var userPresets = JSON.parse(userPresetsKey)
    var out = [], used = ({})
    for (var i = 0; i < micPresets.length; i++) {
      var factory = micPresets[i], override = null
      for (var j = 0; j < userPresets.length; j++)
        if (userPresets[j].key === factory.key) { override = userPresets[j]; break }
      out.push({ key: factory.key, label: override ? override.name : factory.label,
                 group: factory.group, style: factory.style || "",
                 description: (factory.style ? factory.style + " · " : "") + (override ? "Saved settings" : factory.description || micPresetDescription(factory.key)), favourite: presetPrefs.favourites.indexOf(factory.key) >= 0,
                 user: !!override, builtin: true, settings: override ? override.settings : null,
                 factory: factory })
      used[factory.key] = true
    }
    for (var k = 0; k < userPresets.length; k++) {
      var custom = userPresets[k]
      if (!used[custom.key]) out.push({ key: custom.key, label: custom.name, description: "Saved microphone settings", favourite: presetPrefs.favourites.indexOf(custom.key) >= 0, user: true,
                                       builtin: false, settings: custom.settings, factory: null })
    }
    return PresetState.favouritesFirst(out, presetPrefs.favourites)
  }
  readonly property var livePresetCandidates: {
    var out = []
    for (var i = 0; i < micPresets.length; i++) {
      var p = micPresets[i], snapshot = micPresetBase()
      for (var key in p.set) if (key !== "eqPreset") snapshot[key] = p.set[key]
      var bands = eqPresetBands(p.set.eqPreset) || []
      snapshot.eq = []
      for (var j = 0; j < bands.length; j++)
        snapshot.eq.push({ on: true, type: bands[j].type, freq: bands[j].freq, gain: bands[j].gain, q: bands[j].q })
      snapshot.enabled = true
      out.push({ key: p.key, set: snapshot })
    }
    return out
  }
  readonly property string liveSettingsKey: JSON.stringify(m || ({}))
  readonly property string livePresetMatch: PresetState.match(livePresetCandidates, svc ? svc.userPresets : [], m)
  onLiveSettingsKeyChanged: {
    // Reflect daemon state on popup reopen and after changes made elsewhere.
    if (livePresetMatch && livePresetMatch !== selectedMicPresetKey) selectedMicPresetKey = livePresetMatch
  }
  onLivePresetMatchChanged: {
    if (livePresetMatch && livePresetMatch !== selectedMicPresetKey) selectedMicPresetKey = livePresetMatch
  }
  property string selectedMicPresetKey: ""
  Settings { id: presetPrefs; category: "MicrophoneEffects"; property var favourites: [] }
  function toggleFavourite(key) {
    var current = Array.isArray(presetPrefs.favourites) ? presetPrefs.favourites : []
    var next = current.slice(), i = next.indexOf(key)
    if (i >= 0) next.splice(i, 1); else next.push(key)
    presetPrefs.favourites = next
  }
  function micPresetDescription(key) {
    var descriptions = ({ clean: "Natural input with no added processing", voice: "Clear voice with light isolation", meeting: "Speech clarity for calls", "studio-smooth": "Polished studio voice", "night-flight": "Tuned vocal with space and delay", podcast: "Close, consistent spoken voice", tunedtrap: "Tuned vocal with rhythmic effects" })
    var other = {
      'broadcast-speech': 'Full, even speech', 'crystal-speech': 'Bright articulation', 'late-night': 'Warm, quiet speech',
      neon: 'Bright metallic echo', dreamscape: 'Wide, airy hall', 'chorus-angel': 'Layered major harmonies',
      'octave-stack': 'Octave and third', 'dream-duet': 'Soft twin harmonies', 'dark-matter': 'Low cathedral voice',
      telephone: 'Narrow phone filter', intercom: 'Radio speaker', vocoder: 'Robotic carrier',
      direct: 'Dry input', 'low-latency': 'Fast speech chain', balanced: 'Light studio processing'
    }
    return descriptions[key] || other[key] || "Factory microphone preset"
  }
  Settings {
    id: libraryPrefs
    fileName: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/mic-effects/groups.ini"
    category: "Library"
    property string collections: "[]"
    property string slotData: ""
    property bool lockSong: false
    property bool levelMatch: false
    property var recent: []
  }
  property var presetUndo: []
  property var presetRedo: []
  readonly property bool presetModified: !!selectedMicPresetKey && livePresetMatch !== selectedMicPresetKey
  function rememberPresetState() {
    if (svc && svc.settings) { presetUndo = PresetState.pushHistory(presetUndo, svc.settings); presetRedo = [] }
  }
  function restorePresetHistory(from, to) {
    if (!svc || !from.length) return
    to = PresetState.pushHistory(to, svc.settings || ({}))
    var snap = from[0]
    if (!svc.setSettings(snap)) return
    if (from === presetUndo) { presetUndo = from.slice(1); presetRedo = to }
    else { presetRedo = from.slice(1); presetUndo = to }
  }
  property string presetNameDraft: "My preset"
  property bool presetEditorOpen: false
  property string presetEditMode: "new"
  function channelPreset(key) {
    for (var i = 0; i < channelPresets.length; i++) if (channelPresets[i].key === key) return channelPresets[i]
    return null
  }
  function channelPresetIndex() {
    for (var i = 0; i < channelPresets.length; i++)
      if (channelPresets[i].key === selectedMicPresetKey) return i
    return -1
  }
  function openPresetEditor(mode) {
    presetEditMode = mode
    var selected = channelPreset(selectedMicPresetKey)
    if (mode === "rename" && selected) presetNameDraft = selected.label
    else if (mode === "new") presetNameDraft = selected ? selected.label + " copy" : "My preset"
    presetEditorOpen = true
    presetMenu.close()
  }
  function commitPresetEditor() {
    if (!presetNameDraft.trim().length) return
    if (presetEditMode === "rename") {
      if (!svc || !selectedPresetIsUser()) return
      if (!svc.renameUserPreset(selectedMicPresetKey, presetNameDraft.trim())) return
    }
    else if (!saveNewPreset()) return
    presetEditorOpen = false
  }
  function factoryPreset(key) {
    for (var i = 0; i < micPresets.length; i++) if (micPresets[i].key === key) return micPresets[i]
    return null
  }
  function selectedPresetIsUser() {
    var preset = channelPreset(selectedMicPresetKey)
    return !!preset && preset.user
  }
  // Space buttons are starting points, not a mode switch. Each one sets the
  // algorithm plus a sensible physical shape, then the knobs stay yours.
  readonly property var reverbPresets: ({
    room:       { spaceSize: 0.30, spaceDecay: 0.30, spaceTone: 0.58, spacePreDelay: 0.02, spaceDiffusion: 0.52, spaceLowCut: 0.08, spaceModRate: 0.30, spaceModDepth: 0.03, spaceMix: 1.0 },
    hall:       { spaceSize: 0.58, spaceDecay: 0.58, spaceTone: 0.50, spacePreDelay: 0.10, spaceDiffusion: 0.65, spaceLowCut: 0.12, spaceModRate: 0.40, spaceModDepth: 0.08, spaceMix: 1.0 },
    cathedral:  { spaceSize: 0.82, spaceDecay: 0.82, spaceTone: 0.40, spacePreDelay: 0.22, spaceDiffusion: 0.78, spaceLowCut: 0.18, spaceModRate: 0.32, spaceModDepth: 0.12, spaceMix: 1.0 },
    echo:       { spaceSize: 0.55, spaceDecay: 0.42, spaceTone: 0.65, spacePreDelay: 0.28, spaceDiffusion: 0.50, spaceLowCut: 0.06, spaceModRate: 0.50, spaceModDepth: 0.00, spaceMix: 1.0 },
    underwater: { spaceSize: 0.45, spaceDecay: 0.60, spaceTone: 0.15, spacePreDelay: 0.06, spaceDiffusion: 0.60, spaceLowCut: 0.20, spaceModRate: 0.35, spaceModDepth: 0.45, spaceMix: 1.0 },
    trap:       { spaceSize: 0.65, spaceDecay: 0.68, spaceTone: 0.58, spacePreDelay: 0.20, spaceDiffusion: 0.72, spaceLowCut: 0.16, spaceModRate: 0.36, spaceModDepth: 0.10, spaceMix: 0.88 }
  })
  property bool showEqPresets: false
  readonly property string eqKey: JSON.stringify(eqBands)
  property string activeEqPreset: "custom"
  onEqKeyChanged: activeEqPreset = matchEqPreset()
  function eqPresetBands(key) {
    for (var i = 0; i < eqPresets.length; i++) if (eqPresets[i].key === key) return eqPresets[i].bands
    return null
  }
  function matchEqPreset() {
    for (var i = 0; i < eqPresets.length; i++) {
      var want = eqPresets[i].bands
      if (want.length !== eqBands.length) continue
      var match = true
      for (var j = 0; j < want.length; j++) {
        var got = eqBands[j]
        if (!got || got.on === false || got.type !== want[j].type
            || Math.abs(got.freq - want[j].freq) > 0.5
            || Math.abs(got.gain - want[j].gain) > 0.05
            || Math.abs(got.q - want[j].q) > 0.005) { match = false; break }
      }
      if (match) return eqPresets[i].key
    }
    return "custom"
  }
  function applyEqPreset(key) {
    var bands = eqPresetBands(key)
    if (!svc || bands === null) return
    var next = []
    for (var i = 0; i < bands.length; i++)
      next.push({ on: true, type: bands[i].type, freq: bands[i].freq, gain: bands[i].gain, q: bands[i].q })
    eqSel = 0
    rememberPresetState()
    svc.setSetting("eq", next)
  }
  // Channel presets are complete snapshots of the effects rack.  Starting
  // from this quiet baseline is deliberate: a Meeting preset must not inherit
  // Tape, a doubler, delays, or an old tuning key from a previous Trap setup.
  property double lastTempoTap: 0
  function tapTempo() {
    var now = Date.now()
    if (lastTempoTap > 0) {
      var bpm = 60000 / (now - lastTempoTap)
      if (bpm >= 40 && bpm <= 240) root.set("tempoBpm", bpm)
    }
    lastTempoTap = now
  }
  function micPresetBase() {
    return {
      studioMode: false, profileCpu: false,
      voiceIsolation: false, voiceIsolationIntensity: 0.6,
      noiseGate: false, noiseGateIntensity: 0.55,
      autoLevel: false, autoLevelIntensity: 0.6, autoLevelRatio: 0.6, autoLevelThreshold: 0.6,
      compRatio: 0, compAttack: 1.25, compRelease: 37.5, compKnee: 9.54242, compAutoMakeup: true, compMakeupDb: 0, compPeak: false,
      nrAlgorithm: "auto",
      glueComp: false, glueCompIntensity: 0.4,
      limiter: false, limiterBoost: 1 / 3, limiterCeiling: 11 / 12, limiterRelease: 3 / 14,
      truePeak: false, lookaheadLimiter: false, loudnessTarget: false, loudnessTargetLufs: 0.5, feedbackGuard: true,
      deEsser: false, deEsserIntensity: 0.5, deEsserCenter: 5200, deEsserBandwidth: 4000, deEsserSensitivity: 0.5, highPass: true, humFilter: false,
      speechStrength: 0.5, keyStrength: 0.5, floorStrength: 0.5,
      speechAssist: false, keySuppression: false, floorAdapt: false,
      enabled: true, eq: [], chain: [], voice: "none", tape: false, tapeMix: 0.45, ringMod: false, ringModMix: 1.0, megaphone: false, megaphoneMix: 1.0, vocoder: false, vocoderMix: 0.8,
      fxMicropitch: 0, fxChorus: 0, fxFlanger: 0, fxPhaser: 0, fxRotary: 0, fxBitcrush: 0, fxTube: 0, fxTape: 0, fxTransistor: 0, fxSoftClip: 0, fxHardClip: 0, fxWavefold: 0, fxTalkbox: 0,
      enhance: false, enhanceAmount: 0.5,
      enhanceDynamicEq: false, enhanceDynamicEqAmount: 0.5,
      enhanceDePlosive: false, enhanceDePlosiveAmount: 0.5,
      enhanceDeClick: false, enhanceDeClickAmount: 0.5,
      enhanceExciter: false, enhanceExciterAmount: 0.35,
      enhanceRoomTail: false, enhanceRoomTailAmount: 0.4,
      enhanceBands: ({ comp: [1, 1, 1], eqOn: [false, false], eqCenter: [1800, 4200], eqThreshold: [0.08, 0.06], eqRange: [0.25, 0.25] }),
      // Explicit defaults prevent pitch settings from leaking between presets.
      autoTune: false, autoTuneSpeed: 0.5, autoTuneAmount: 1.0,
      autoTuneHumanize: 0, autoTuneVibrato: 0, naturalTune: 0, formantPreserve: 0,
      tuneMode: 0, tuneAttackMs: 0, tuneReleaseMs: 0, tuneVibrato: 0, tuneThroatLength: 0,
      autoTuneScale: "chromatic", // Keep song key and latched notes across presets.
      pitch: 0, formant: 0, doubler: false, doublerMix: 0.35, harmony: false, harmonyMix: 0.2,
      harmonyInterval1: 0, harmonyInterval2: 7, harmonyMix2: 0,
      harmonyInterval3: 0, harmonyInterval4: 0, harmonyMix3: 0, harmonyMix4: 0,
      harmonyMode: 'scale', harmonyPreset: 'custom', harmonyDelay1: 0, harmonyDelay2: 0, harmonyDelay3: 0, harmonyDelay4: 0, compMix: 1.0, pitchMix: 1.0,
      tempoBpm: 120, delaySync: "off", spaceShimmerAmount: 0, spaceReverseAmount: 0, spaceGranularAmount: 0, spaceFilteredEchoAmount: 0, spaceDuckAmount: 0,
      space: "none", spaceSize: 0.5, spaceDecay: 0.5, spaceTone: 0.5, spacePreDelay: 0, spaceDiffusion: 0.5, spaceLowCut: 0, spaceModRate: 0.5, spaceModDepth: 0, spaceMix: 1.0,
      slapDelay: false, slapDelayMix: 0.18, slapDelayTime: 0.4,
      longDelay: false, longDelayMix: 0.28, longDelayTime: 0.4, longDelayFeedback: 0.32, longDelayTone: 0.45
    }
  }
  function libraryPatch(key) {
    let chosen = channelPreset(key)
    if (!chosen) return null
    let settings = chosen.user ? chosen.settings : livePresetCandidates.find(p => p.key === key).set
    let patch = Object.assign({},settings)
    if (libraryPrefs.lockSong) {
      patch.autoTuneKey = m.autoTuneKey || 'c'
      patch.autoTuneScale = m.autoTuneScale || 'chromatic'
      patch.autoTuneNotes = m.autoTuneNotes || []
    }
    if (libraryPrefs.levelMatch) {
      patch.limiter = true
      patch.loudnessTarget = true
      patch.loudnessTargetLufs = .5
    }
    return patch
  }
  function applyMicPreset(key) {
    if (!svc) return
    let patch = libraryPatch(key)
    if (!patch) return
    rememberPresetState()
    if (!svc.setSettings(patch)) return
    libraryPrefs.recent = [key].concat(libraryPrefs.recent.filter(k => k !== key)).slice(0,12)
    setTuneSelection(patch.autoTuneNotes || m.autoTuneNotes || [])
    tuneKeySelection = patch.autoTuneKey || m.autoTuneKey || 'c'
    tuneScaleSelection = patch.autoTuneScale || 'chromatic'
    eqSel = 0
  }
  function saveSelectedPreset() {
    if (!svc || !selectedMicPresetKey) return
    var preset = channelPreset(selectedMicPresetKey)
    return !!preset && preset.user && svc.saveUserPreset(preset.key, preset.label)
  }
  function saveNewPreset() {
    if (!svc) return
    var name = presetNameDraft.trim()
    if (!name.length) name = "My preset"
    var key = "user-" + Date.now()
    if (!svc.saveUserPreset(key, name)) return false
    return true
  }
  function removeSelectedPreset() {
    if (!svc || !selectedPresetIsUser()) return
    var preset = channelPreset(selectedMicPresetKey)
    var wasBuiltin = preset && preset.builtin
    svc.deleteUserPreset(selectedMicPresetKey)
    if (wasBuiltin) {
      var factory = factoryPreset(selectedMicPresetKey)
      if (factory) {
        presetNameDraft = factory.label
        let candidate = livePresetCandidates.find(p => p.key === factory.key)
        if (candidate) svc.setSettings(candidate.set)
      }
    } else {
      selectedMicPresetKey = ""
      presetNameDraft = "My preset"
    }
  }
  function applyReverbPreset(kind) {
    if (!svc) return
    var patch = { space: kind }
    var preset = reverbPresets[kind]
    if (preset) for (var setting in preset) patch[setting] = preset[setting]
    svc.setSettings(patch)
  }

  // A knob. Vertical drag turns it — the gesture every plugin uses — and a
  // double-click puts it back to stock, matching the faders.
  component Knob: RackKnob { fg: root.fg; fontFamily: root.fontFamily }

  // A console fader: a cut channel with a metal cap, for the two values that
  // really are "how much of a range" rather than "what value".
  component Fader: Item {
    id: fd
    property string label: ""
    property string readout: ""
    property real value: 0.5
    property real from: 0
    property real to: 1
    property real defaultValue: NaN
    property real inputMin: from
    property real inputMax: to
    property int inputDecimals: 1
    signal moved(real v)
    signal released(real v)
    property real live: value
    width: parent ? parent.width : 200
    height: root.rowH
    readonly property real frac: (live - from) / Math.max(0.0001, to - from)
    function openInput() {
      fdEdit.text = (inputMin + (live - from) / Math.max(0.0001, to - from) * (inputMax - inputMin)).toFixed(inputDecimals)
      fdEdit.forceActiveFocus()
      fdEdit.selectAll()
    }
    function acceptInput() {
      var n = Number(fdEdit.text.trim().replace(/[^0-9.+-]/g, ""))
      if (isFinite(n)) {
        var f = Math.max(0, Math.min(1, (n - inputMin) / (inputMax - inputMin)))
        fd.live = from + f * (to - from)
        fd.moved(fd.live)
        fd.released(fd.live)
      }
      fdEdit.focus = false
    }
    Eng { id: fdL; anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: fd.label; tracking: 0.1 }
    Item {
      id: fdV
      anchors.right: chn.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(52); height: Style.font.caption + Style.space(4)
      SafeText { anchors.centerIn: parent; visible: !fdEdit.activeFocus; text: fd.readout; color: root.fg; font.family: root.fontFamily; font.pixelSize: Style.font.caption }
      MouseArea { anchors.fill: parent; visible: !fdEdit.activeFocus; cursorShape: Qt.IBeamCursor; onClicked: fd.openInput() }
      TextInput {
        id: fdEdit
        anchors.fill: parent
        visible: activeFocus
        horizontalAlignment: TextInput.AlignHCenter
        verticalAlignment: TextInput.AlignVCenter
        color: root.fg; font.family: root.fontFamily; font.pixelSize: Style.font.caption
        selectByMouse: true
        validator: RegularExpressionValidator { regularExpression: /[-+]?\d*\.?\d*/ }
        onEditingFinished: fd.acceptInput()
      }
    }
    Rectangle {
      id: chn
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: Math.max(Style.space(90), parent.width * 0.45)
      height: Style.space(5)
      color: Qt.rgba(0, 0, 0, 0.55)
      border.width: 1
      border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.10)
      Rectangle {
        height: parent.height - 2; y: 1; x: 1
        width: Math.max(0, (parent.width - 2) * fd.frac)
        color: root.dim
      }
      Rectangle {   // the cap
        width: Style.space(8)
        height: Style.space(14)
        y: (parent.height - height) / 2
        x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * fd.frac))
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.22)
        border.width: 1
        border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, fdArea.containsMouse || fdArea.pressed ? 0.5 : 0.28)
      }
      MouseArea {
        id: fdArea
        anchors.fill: parent
        anchors.margins: -Style.space(6)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        property real lastRelease: 0
        function at(mx) {
          var f = Math.max(0, Math.min(1, (mx + Style.space(6)) / chn.width))
          return fd.from + f * (fd.to - fd.from)
        }
        onPressed: function(mouse) { fd.live = at(mouse.x); fd.moved(fd.live) }
        onPositionChanged: function(mouse) { if (pressed) { fd.live = at(mouse.x); fd.moved(fd.live) } }
        onReleased: {
          var now = Date.now()
          if (!isNaN(fd.defaultValue) && now - lastRelease < 350) {
            lastRelease = 0; fd.live = fd.defaultValue; fd.released(fd.defaultValue); return
          }
          lastRelease = now
          fd.released(fd.live)
        }
      }
    }
    onValueChanged: if (!fdArea.pressed) live = value
  }

  // A push button in the console's idiom.
  component Push: RackPush { fg: root.fg; fontFamily: root.fontFamily; accent: root.accent }

  // A single octave is enough because the tuner works in pitch classes: C is
  // allowed in every octave. Outlined keys belong to the chosen key/scale;
  // filled keys are the notes the corrector can currently land on.
  component PianoKey: Rectangle {
    id: pk
    property string note: "c"
    property bool accidental: false
    property bool guide: false
    property bool on: false
    signal picked()
    radius: Style.space(2)
    color: on ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, accidental ? 0.72 : 0.42)
              : accidental ? Qt.rgba(0.02, 0.02, 0.02, 0.94)
                           : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.09)
    border.width: guide ? 2 : 1
    border.color: on ? Qt.lighter(root.accent, 1.25)
                      : guide ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.72)
                              : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, accidental ? 0.22 : 0.14)
    SafeText {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Style.space(4)
      text: pk.note.toUpperCase()
      color: pk.on || pk.accidental ? root.fg : root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
    }
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: pk.picked()
    }
  }

  // ---- the EQ ------------------------------------------------------------
  readonly property var eqBands: (m && m.eq) ? m.eq : []
  property int eqSel: 0
  readonly property var eqTypeLabels: ({ bell: "Bell", lowshelf: "Lo Shelf", highshelf: "Hi Shelf",
                                         highpass: "Hi-Pass", lowpass: "Lo-Pass", notch: "Notch" })
  readonly property var eqGainless: ({ highpass: true, lowpass: true, notch: true })
  readonly property var eqQless: ({ lowshelf: true, highshelf: true })
  function eqSet(i, key, value) {
    if (!svc || i < 0 || i >= eqBands.length) return
    var out = JSON.parse(JSON.stringify(eqBands))
    out[i][key] = value
    rememberPresetState()
    svc.setSetting("eq", out)
  }
  function eqAdd() {
    if (!svc || eqBands.length >= 8) return
    var out = JSON.parse(JSON.stringify(eqBands))
    out.push({ on: true, type: "bell", freq: 1000, gain: 0, q: 0.707 })
    eqSel = out.length - 1
    rememberPresetState()
    svc.setSetting("eq", out)
  }
  function eqRemove(i) {
    if (!svc || i < 0 || i >= eqBands.length) return
    var out = JSON.parse(JSON.stringify(eqBands))
    out.splice(i, 1)
    if (eqSel >= out.length) eqSel = Math.max(0, out.length - 1)
    rememberPresetState()
    svc.setSetting("eq", out)
  }
  // RBJ cookbook, transcribed from Biquad:: in mic.cpp — including the fixed
  // 0.9 shelf slope — so the curve is the filter that is actually running.
  function eqCoeffs(type, rate, f, q, gainDb) {
    var w = 2 * Math.PI * Math.min(f, rate * 0.45) / rate
    var c = Math.cos(w), sn = Math.sin(w), al = sn / (2 * q), a0
    if (type === "highpass") { a0 = 1 + al; return { b0:(1+c)/2/a0, b1:-(1+c)/a0, b2:(1+c)/2/a0, a1:-2*c/a0, a2:(1-al)/a0 } }
    if (type === "lowpass")  { a0 = 1 + al; return { b0:(1-c)/2/a0, b1:(1-c)/a0,  b2:(1-c)/2/a0, a1:-2*c/a0, a2:(1-al)/a0 } }
    if (type === "notch")    { a0 = 1 + al; return { b0:1/a0, b1:-2*c/a0, b2:1/a0, a1:-2*c/a0, a2:(1-al)/a0 } }
    var A = Math.pow(10, gainDb / 40)
    if (type === "lowshelf" || type === "highshelf") {
      var sa = sn / 2 * Math.sqrt((A + 1/A) * (1/0.9 - 1) + 2)
      var sq = 2 * Math.sqrt(A) * sa
      if (type === "lowshelf") {
        a0 = (A+1) + (A-1)*c + sq
        return { b0:A*((A+1)-(A-1)*c+sq)/a0, b1:2*A*((A-1)-(A+1)*c)/a0, b2:A*((A+1)-(A-1)*c-sq)/a0,
                 a1:-2*((A-1)+(A+1)*c)/a0, a2:((A+1)+(A-1)*c-sq)/a0 }
      }
      a0 = (A+1) - (A-1)*c + sq
      return { b0:A*((A+1)+(A-1)*c+sq)/a0, b1:-2*A*((A-1)+(A+1)*c)/a0, b2:A*((A+1)+(A-1)*c-sq)/a0,
               a1:2*((A-1)-(A+1)*c)/a0, a2:((A+1)-(A-1)*c-sq)/a0 }
    }
    a0 = 1 + al/A
    return { b0:(1+al*A)/a0, b1:-2*c/a0, b2:(1-al*A)/a0, a1:-2*c/a0, a2:(1-al/A)/a0 }
  }
  function eqBandDb(co, w) {
    var c1 = Math.cos(w), s1 = Math.sin(w), c2 = Math.cos(2*w), s2 = Math.sin(2*w)
    var nr = co.b0 + co.b1*c1 + co.b2*c2, ni = -(co.b1*s1 + co.b2*s2)
    var dr = 1 + co.a1*c1 + co.a2*c2,     di = -(co.a1*s1 + co.a2*s2)
    var den = dr*dr + di*di
    return 10 * Math.log10((nr*nr + ni*ni) / (den > 1e-20 ? den : 1e-20))
  }
  function eqCurveDb(f) {
    var rate = 48000, total = 0
    for (var i = 0; i < eqBands.length; i++) {
      var b = eqBands[i]
      if (!b || b.on === false) continue
      total += eqBandDb(eqCoeffs(b.type, rate, b.freq, b.q, b.gain), 2 * Math.PI * Math.min(f, rate * 0.49) / rate)
    }
    return total
  }

  // ---- stage editors -----------------------------------------------------
  // A plain engage switch: the two filter units have nothing else to say.
  Component {
    id: switchUnit
    Column {
      spacing: Style.space(6)
      readonly property string key: root.stage === "hpf" ? "highPass" : "humFilter"
      Push {
        text: "Engage"
        on: root.stage === "hpf" ? !!root.m.highPass : !!root.m.humFilter
        enabled: !!root.svc
        onClicked: root.set(parent.key, !(root.stage === "hpf" ? root.m.highPass : root.m.humFilter))
      }
      Eng {
        text: root.stage === "hpf" ? "80 Hz · rumble and handling"
                                   : "50/60 Hz and first harmonic · mains buzz"
        tracking: 0.06
      }
    }
  }
  Component {
    id: nrUnit
    Column {
      spacing: Style.space(8)
      Row {
        spacing: Style.space(6)
        Push { text: "Engage"; on: !!root.m.voiceIsolation; enabled: !!root.svc
               onClicked: root.set("voiceIsolation", !root.m.voiceIsolation) }
        Push { text: "Studio"; hint: "Use Studio dynamics and prefer RNNoise in Automatic mode."; on: !!root.m.studioMode; enabled: !!root.svc
               onClicked: root.set("studioMode", !root.m.studioMode) }
        ComboBox {
          id: nrAlgorithmPick
          objectName: "noiseAlgorithm"
          Accessible.name: "Noise reduction algorithm"
          width: Style.space(122)
          height: root.rowH
          enabled: !!root.svc
          model: root.nrAlgorithms
          textRole: "label"
          currentIndex: root.nrAlgorithmIndex()
          onActivated: function(index) { root.set("nrAlgorithm", String(root.nrAlgorithms[index].value)) }
          contentItem: SafeText {
            leftPadding: Style.space(7); rightPadding: Style.space(20)
            verticalAlignment: Text.AlignVCenter
            text: nrAlgorithmPick.displayText; color: root.fg
            font.family: root.fontFamily; font.pixelSize: Style.font.body
            elide: Text.ElideRight
          }
          indicator: SafeText {
            x: nrAlgorithmPick.width - width - Style.space(7)
            anchors.verticalCenter: parent.verticalCenter
            text: "⌄"; color: root.dim; font.family: root.fontFamily
            font.pixelSize: Style.font.body
          }
          background: Rectangle {
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.055)
            border.width: 1
            border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, nrAlgorithmPick.activeFocus ? 0.44 : 0.17)
          }
          delegate: ItemDelegate {
            required property var modelData
            required property int index
            width: nrAlgorithmPick.width
            text: modelData.label
            highlighted: nrAlgorithmPick.highlightedIndex === index
            contentItem: SafeText { text: modelData.label; color: root.fg; font.family: root.fontFamily; font.pixelSize: Style.font.body; verticalAlignment: Text.AlignVCenter }
            background: Rectangle { color: parent.highlighted ? Qt.rgba(root.accent.r,root.accent.g,root.accent.b,0.22) : root.menuSurface }
          }
          popup: Popup {
            y: nrAlgorithmPick.height
            width: nrAlgorithmPick.width
            implicitHeight: contentItem.implicitHeight
            padding: 0
            contentItem: ListView { clip: true; implicitHeight: contentHeight; model: nrAlgorithmPick.popup.visible ? nrAlgorithmPick.delegateModel : null; currentIndex: nrAlgorithmPick.highlightedIndex }
            background: Rectangle { color: root.menuSurface; border.color: Qt.rgba(root.fg.r,root.fg.g,root.fg.b,0.2) }
          }
        }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        Knob {
          label: "Amount"; defaultValue: 0.6
          value: root.num("voiceIsolationIntensity", 0.6)
          readout: Math.round(live * 100) + "%"
          onReleased: function(v) { root.set("voiceIsolationIntensity", v) }
        }
      }
      Eng { visible: root.advancedView && root.stageOn("nr") && !root.neuralActive; text: "Speech requires RNNoise" }
      Eng { text: !root.stageOn("nr") ? "NR bypassed" : root.svc.mic.processingFallback ? "Classic fallback" : root.m.nrAlgorithm === "rnnoise" || (root.m.studioMode && root.m.nrAlgorithm !== "classic") ? "RNNoise · 30 ms" : "Classic · 43 ms"; tracking: 0.06 }
      Row {
        width: parent.width
        spacing: Style.space(7)
        visible: root.neuralActive
        Eng { id: reductionLabel; text: "RNNoise cut"; anchors.verticalCenter: parent.verticalCenter }
        Rectangle {
          width: Math.max(0,parent.width - reductionLabel.width - reductionValue.width - 2*parent.spacing); height: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          color: Qt.rgba(root.fg.r,root.fg.g,root.fg.b,0.08)
          Rectangle { width: parent.width * root.nrSuppressionPercent(root.svc ? root.svc.noiseReductionDb : 0) / 100; height: parent.height; color: root.accent }
        }
        SafeText { id: reductionValue; text: root.svc ? root.svc.noiseReductionDb.toFixed(1) + " dB" : "—"; color: root.dim; font.family: root.fontFamily; font.pixelSize: Style.font.caption }
      }
      Row {
        visible: root.advancedView
        width: parent.width
        spacing: Style.space(6)
        Repeater {
          model: [
            {label:'Speech', key:'speechAssist', strength:'speechStrength', help:'Reduce noise during pauses using RNNoise speech confidence.'},
            {label:'Keys', key:'keySuppression', strength:'keyStrength', help:'Attenuate brief keyboard-like clicks detected before suppression.'},
            {label:'Floor', key:'floorAdapt', strength:'floorStrength', help:'Reduce steady background noise in three frequency bands.'}
          ]
          delegate: Column {
            id: assist
            required property var modelData
            width: Math.floor((parent.width - parent.spacing * 2) / 3)
            spacing: Style.space(6)
            Push {
              id: toggle
              objectName: assist.modelData.key
              width: parent.width
              text: assist.modelData.label; hint: assist.modelData.help
              enabled: assist.modelData.key === 'speechAssist' ? root.neuralActive : root.stageOn('nr')
              on: enabled && !!root.m[assist.modelData.key]
              onClicked: root.set(assist.modelData.key, !on)
            }
            Knob {
              anchors.horizontalCenter: parent.horizontalCenter
              enabled: toggle.on; opacity: enabled ? 1 : 0.45
              label: 'Strength'; defaultValue: 0.5
              value: root.num(assist.modelData.strength, 0.5)
              readout: Math.round(live * 100) + '%'
              onReleased: function(v) { root.set(assist.modelData.strength, v) }
            }
          }
        }
      }
    }
  }
  Component {
    id: gateUnit
    Column {
      spacing: Style.space(8)
      Push { text: root.m.studioMode ? "Expand" : "Engage"; on: !!root.m.noiseGate; enabled: !!root.svc
             onClicked: root.set("noiseGate", !root.m.noiseGate) }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        Knob {
          label: "Thresh"; defaultValue: 0.55
          value: root.num("noiseGateIntensity", 0.55)
          readout: Math.round(root.gateThresholdDb(live)) + " dB"
          inputMin: -60; inputMax: -15; inputUnit: "dB"
          onReleased: function(v) { root.set("noiseGateIntensity", v) }
        }
      }
    }
  }
  Component {
    id: compUnit
    Column {
      spacing: Style.space(8)
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        Push { text: "Main"; on: !!root.m.autoLevel; enabled: !!root.svc
               onClicked: root.set("autoLevel", !root.m.autoLevel) }
        Push { text: "Glue"; on: !!root.m.glueComp; enabled: !!root.svc
               onClicked: root.set("glueComp", !root.m.glueComp) }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        Knob {
          label: "Ratio"; defaultValue: root.m.studioMode ? 3.4 / 19 : 0.6
          readonly property real legacyRatio: root.num("autoLevelRatio", 0.6)
          value: root.m.studioMode ? ((root.m.compRatio || root.compRatio(legacyRatio)) - 1) / 19 : legacyRatio
          readout: (root.m.studioMode ? 1 + 19 * live : root.compRatio(live)).toFixed(1) + ":1"
          inputMin: root.m.studioMode ? 1 : 2; inputMax: root.m.studioMode ? 20 : 6; inputDecimals: 1; inputUnit: ":1"
          onReleased: function(v) { if (root.m.studioMode) root.set("compRatio", 1 + 19 * v); else root.set("autoLevelRatio", v) }
        }
        Knob {
          label: "Thresh"; defaultValue: 0.6
          value: root.num("autoLevelThreshold", root.num("autoLevelIntensity", 0.6))
          readout: Math.round(root.compThresholdDb(live)) + " dB"
          inputMin: -14; inputMax: root.m.studioMode ? -48 : -32; inputUnit: "dB"
          onReleased: function(v) { root.set("autoLevelThreshold", v) }
        }
        Knob {
          label: "Mix"; defaultValue: 1.0
          value: root.num("compMix", 1.0)
          readout: Math.round(live * 100) + "%"
          onReleased: function(v) { root.set("compMix", v) }
        }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: !!root.m.glueComp
        Knob {
          label: "Glue"; defaultValue: 0.4
          value: root.num("glueCompIntensity", 0.4)
          readout: Math.round(live * 100) + "%"
          onReleased: function(v) { root.set("glueCompIntensity", v) }
        }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        visible: !!root.m.studioMode
        Knob { label: "Attack"; defaultValue: 1.15 / 99.9; value: (root.num("compAttack", 1.25)-.1)/99.9; readout: root.num("compAttack", 1.25).toFixed(2)+" ms"; inputMin: .1; inputMax: 100; inputUnit: "ms"; onReleased: function(v) { root.set("compAttack", .1+99.9*v) } }
        Knob { label: "Release"; defaultValue: 27.5/990; value: (root.num("compRelease", 37.5)-10)/990; readout: Math.round(root.num("compRelease", 37.5))+" ms"; inputMin: 10; inputMax: 1000; inputUnit: "ms"; onReleased: function(v) { root.set("compRelease", 10+990*v) } }
        Knob { label: "Knee"; defaultValue: 9.54242/12; value: root.num("compKnee", 9.54242)/12; readout: root.num("compKnee", 9.54242).toFixed(1)+" dB"; inputMin: 0; inputMax: 12; inputUnit: "dB"; onReleased: function(v) { root.set("compKnee", 12*v) } }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        visible: !!root.m.studioMode
        Push { text: root.num("compAutoMakeup", true) ? "Auto makeup" : "Manual makeup"; on: !!root.num("compAutoMakeup", true); enabled: !!root.svc; onClicked: root.set("compAutoMakeup", !root.num("compAutoMakeup", true)) }
        Push { text: root.num("compPeak", false) ? "Peak" : "RMS"; on: !!root.num("compPeak", false); enabled: !!root.svc; onClicked: root.set("compPeak", !root.num("compPeak", false)) }
        Knob { visible: !root.num("compAutoMakeup", true); label: "Makeup"; defaultValue: 0; value: root.num("compMakeupDb", 0)/18; readout: root.db(root.num("compMakeupDb", 0))+" dB"; inputMin: 0; inputMax: 18; inputUnit: "dB"; onReleased: function(v) { root.set("compMakeupDb", 18*v) } }
      }
      Eng { text: "Main catches peaks; Glue holds the vocal in the mix"; tracking: 0.06 }
    }
  }
  Component {
    id: enhanceUnit
    Enhance {
      objectName: "enhanceEditor"
      settings: root.m; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily
      changeSetting: function(k,v) { root.set(k,v) }
    }
  }
  Component {
    id: limiterUnit
    Column {
      spacing: Style.space(8)
      Push { text: "Engage"; on: !!root.m.limiter; enabled: !!root.svc
             onClicked: root.set("limiter", !root.m.limiter) }
      Push { text: "Intersample safety"; on: !!root.m.truePeak; enabled: !!root.svc
             onClicked: root.set("truePeak", !root.m.truePeak) }
      Push { text: "Lookahead · 5 ms"; hint: "Check estimated peaks between samples before playing the delayed signal."; on: !!root.m.lookaheadLimiter; enabled: !!root.m.limiter
             onClicked: root.set("lookaheadLimiter", !root.m.lookaheadLimiter) }
      Push { text: "Automatic loudness target"; hint: "Adjust gain before the limiter using a K-weighted loudness estimate."; on: !!root.m.loudnessTarget; enabled: !!root.svc
             onClicked: root.set("loudnessTarget", !root.m.loudnessTarget) }
      Push { text: "Monitor feedback guard"; on: root.m.feedbackGuard !== false; enabled: !!root.svc
             onClicked: root.set("feedbackGuard", root.m.feedbackGuard === false) }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        Knob {
          label: "Boost"; defaultValue: 1 / 3
          value: root.num("limiterBoost", 1 / 3)
          readout: root.db(root.limiterBoostDb(live)) + " dB"
          inputMin: 0; inputMax: 18; inputDecimals: 1; inputUnit: "dB"
          onReleased: function(v) { root.set("limiterBoost", v) }
        }
        Knob {
          label: "Ceiling"; defaultValue: 11 / 12
          value: root.num("limiterCeiling", 11 / 12)
          readout: root.db(root.limiterCeilingDb(live)) + " dB"
          inputMin: -12; inputMax: 0; inputDecimals: 1; inputUnit: "dB"
          onReleased: function(v) { root.set("limiterCeiling", v) }
        }
        Knob {
          label: "Release"; defaultValue: 3 / 14
          value: root.num("limiterRelease", 3 / 14)
          readout: Math.round(root.limiterReleaseMs(live)) + " ms"
          inputMin: 20; inputMax: 300; inputUnit: "ms"
          onReleased: function(v) { root.set("limiterRelease", v) }
        }
        Knob {
          label: "Target"; defaultValue: 0.5
          value: root.num("loudnessTargetLufs", 0.5)
          readout: ("-" + (30 - 18 * live).toFixed(1)) + " LUFS"
          inputMin: -30; inputMax: -12; inputDecimals: 1; inputUnit: "LUFS"
          onReleased: function(v) { root.set("loudnessTargetLufs", v) }
        }
      }
      Eng { text: "At chain end, Ceiling limits final level · intersample FIR uses under 0.2 ms of history; estimate is not certified true peak"; tracking: 0.05 }
    }
  }
  Component {
    id: deessUnit
    Column {
      spacing: Style.space(8)
      Push { text: "Engage"; on: !!root.m.deEsser; enabled: !!root.svc
             onClicked: root.set("deEsser", !root.m.deEsser) }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: !!root.m.studioMode
        spacing: Style.space(4)
        Knob { label: "Center"; defaultValue: 2700/7500; value: (root.num("deEsserCenter", 5200)-2500)/7500; readout: root.hz(root.num("deEsserCenter", 5200))+" Hz"; inputMin: 2500; inputMax: 10000; inputUnit: "Hz"; onReleased: function(v) { root.set("deEsserCenter", 2500+7500*v) } }
        Knob { label: "Width"; defaultValue: 3500/7500; value: (root.num("deEsserBandwidth", 4000)-500)/7500; readout: root.hz(root.num("deEsserBandwidth", 4000))+" Hz"; inputMin: 500; inputMax: 8000; inputUnit: "Hz"; onReleased: function(v) { root.set("deEsserBandwidth", 500+7500*v) } }
        Knob { label: "Sense"; defaultValue: .5; value: root.num("deEsserSensitivity", .5); readout: Math.round(live*100)+"%"; onReleased: function(v) { root.set("deEsserSensitivity", v) } }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        Knob {
          label: "Amount"; defaultValue: 0.5
          value: root.num("deEsserIntensity", 0.5)
          readout: root.m.studioMode ? (live * 9).toFixed(1) + " dB" : Math.round(live * 100) + "%"
          onReleased: function(v) { root.set("deEsserIntensity", v) }
        }
      }
    }
  }
  Component {
    id: fxUnit
    Column {
      spacing: Style.space(8)
      CreativeFx { width: parent.width; settings: root.m; changeSetting: function(k, v) { root.set(k, v) } }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        Push { text: "Tape"; on: !!root.m.tape; enabled: !!root.svc
               onClicked: root.setFx("tape", !root.m.tape) }
        Push { text: "Ring"; on: !!root.m.ringMod; enabled: !!root.svc
               onClicked: root.setFx("ringMod", !root.m.ringMod) }
        Push { text: "Vocoder"; on: !!root.m.vocoder; enabled: !!root.svc
               onClicked: root.setFx("vocoder", !root.m.vocoder) }
        Push { text: "Mega"; on: !!root.m.megaphone; enabled: !!root.svc
               onClicked: root.setFx("megaphone", !root.m.megaphone) }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        Knob {
          visible: !!root.m.tape
          label: "Tape"; defaultValue: 0.45
          value: root.num("tapeMix", 0.45)
          readout: Math.round(live * 100) + "%"
          onReleased: function(v) { root.set("tapeMix", v) }
        }
        Knob {
          visible: !!root.m.ringMod
          label: "Ring"; defaultValue: 1.0
          value: root.num("ringModMix", 1.0)
          readout: Math.round(live * 100) + "%"
          onReleased: function(v) { root.set("ringModMix", v) }
        }
        Knob {
          visible: !!root.m.vocoder
          label: "Vocode"; defaultValue: 1.0
          value: root.num("vocoderMix", 1.0)
          readout: Math.round(live * 100) + "%"
          onReleased: function(v) { root.set("vocoderMix", v) }
        }
        Knob {
          visible: !!root.m.megaphone
          label: "Mega"; defaultValue: 1.0
          value: root.num("megaphoneMix", 1.0)
          readout: Math.round(live * 100) + "%"
          onReleased: function(v) { root.set("megaphoneMix", v) }
        }
      }
      Eng { text: "Independent parallel inserts — stack any combination"; tracking: 0.06 }
    }
  }
  Component {
    id: verbUnit
    Column {
      spacing: Style.space(8)
      Flow {
        width: parent.width
        spacing: Style.space(4)
        Repeater {
          model: root.svc ? root.svc.spaceOptions : []
          delegate: Push {
            required property var modelData
            text: root.spaceLabel(modelData)
            on: (root.m.space || "none") === modelData
            enabled: !!root.svc
            onClicked: root.applyReverbPreset(modelData)
          }
        }
      }
      Column {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(7)
        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(4)
          Knob {
            label: "Size"; defaultValue: 0.5
            value: root.num("spaceSize", 0.5)
            readout: Math.round(live * 100) + "%"
            onReleased: function(v) { root.set("spaceSize", v) }
          }
          Knob {
            label: "Decay"; defaultValue: 0.5
            value: root.num("spaceDecay", 0.5)
            readout: Math.round(live * 100) + "%"
            onReleased: function(v) { root.set("spaceDecay", v) }
          }
          Knob {
            label: "Tone"; defaultValue: 0.5
            value: root.num("spaceTone", 0.5)
            readout: live < 0.34 ? "Dark" : live > 0.66 ? "Bright" : "Warm"
            onReleased: function(v) { root.set("spaceTone", v) }
          }
        }
        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(4)
          Knob {
            label: "Pre"; defaultValue: 0
            value: root.num("spacePreDelay", 0)
            readout: Math.round(live * 120) + " ms"
            inputMin: 0; inputMax: 120; inputUnit: "ms"
            onReleased: function(v) { root.set("spacePreDelay", v) }
          }
          Knob {
            label: "Diffuse"; defaultValue: 0.5
            value: root.num("spaceDiffusion", 0.5)
            readout: Math.round(live * 100) + "%"
            onReleased: function(v) { root.set("spaceDiffusion", v) }
          }
          Knob {
            label: "Lo Cut"; defaultValue: 0
            value: root.num("spaceLowCut", 0)
            readout: live < 0.02 ? "Off" : Math.round(35 + live * 465) + " Hz"
            inputMin: 35; inputMax: 500; inputUnit: "Hz"
            onReleased: function(v) { root.set("spaceLowCut", v) }
          }
        }
        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(4)
          Knob {
            label: "Rate"; defaultValue: 0.5
            value: root.num("spaceModRate", 0.5)
            readout: (0.08 + live * 0.92).toFixed(2) + " Hz"
            inputMin: 0.08; inputMax: 1.0; inputDecimals: 2; inputUnit: "Hz"
            onReleased: function(v) { root.set("spaceModRate", v) }
          }
          Knob {
            label: "Depth"; defaultValue: 0
            value: root.num("spaceModDepth", root.num("spaceMod", 0))
            readout: Math.round(live * 100) + "%"
            onReleased: function(v) { root.set("spaceModDepth", v) }
          }
          Knob {
            label: "Room Mix"; defaultValue: 1.0
            value: root.num("spaceMix", 1.0)
            readout: Math.round(live * 100) + "%"
            onReleased: function(v) { root.set("spaceMix", v) }
          }
        }
        Eng { anchors.horizontalCenter: parent.horizontalCenter; text: "Pick a space, then make it yours"; tracking: 0.06 }
      }
      Rectangle { width: parent.width; height: 1; color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.10) }
      Flow {
        width: parent.width; spacing: Style.space(5)
        Push { text: "Tap"; onClicked: root.tapTempo() }
        Knob { label: "BPM"; value: Math.max(0, Math.min(1, (root.num("tempoBpm", 120) - 40) / 200)); readout: Math.round(40 + live * 200); inputMin: 40; inputMax: 240; inputDecimals: 1; inputUnit: " BPM"; onReleased: function(v) { root.set("tempoBpm", 40 + v * 200) } }
        Repeater { model: ["Shimmer", "Reverse", "Grain", "Echo", "Duck"]
          delegate: Knob {
            required property int index
            required property string modelData
            property var keys: ["spaceShimmerAmount", "spaceReverseAmount", "spaceGranularAmount", "spaceFilteredEchoAmount", "spaceDuckAmount"]
            label: modelData; value: root.num(keys[index], 0); readout: Math.round(live * 100) + "%"
            onReleased: function(v) { root.set(keys[index], v) }
          }
        }
      }
      Flow {
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        spacing: Style.space(4)
        Repeater {
          model: [{id:"off", label:"Free"}, {id:"quarter", label:"1/4"}, {id:"eighth", label:"1/8"}, {id:"dottedEighth", label:" dotted"}, {id:"triplet", label:"Triplet"}]
          delegate: Push { required property var modelData; text: modelData.label; on: (root.m.delaySync || "off") === modelData.id; onClicked: root.set("delaySync", modelData.id) }
        }
      }
      Eng { text: "PARALLEL DELAY SENDS"; tracking: 0.06 }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        Push { text: "Slap Send"; on: !!root.m.slapDelay; enabled: !!root.svc
               onClicked: root.set("slapDelay", !root.m.slapDelay) }
        Push { text: "Long Send"; on: !!root.m.longDelay; enabled: !!root.svc
               onClicked: root.set("longDelay", !root.m.longDelay) }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        Knob { label: "Slap"; defaultValue: 0.18; value: root.num("slapDelayMix", 0.18)
               readout: Math.round(live * 100) + "%"; onReleased: function(v) { root.set("slapDelayMix", v) } }
        Knob { label: "Slap Time"; defaultValue: 0.4; value: root.num("slapDelayTime", 0.4); inputMin: 70; inputMax: 160; inputUnit: "ms"
               readout: Math.round(70 + live * 90) + " ms"; onReleased: function(v) { root.set("slapDelayTime", v) } }
        Knob { label: "Long"; defaultValue: 0.28; value: root.num("longDelayMix", 0.28)
               readout: Math.round(live * 100) + "%"; onReleased: function(v) { root.set("longDelayMix", v) } }
        Knob { label: "Time"; defaultValue: 0.4; value: root.num("longDelayTime", 0.4); inputMin: 220; inputMax: 1000; inputUnit: "ms"
               readout: Math.round(220 + live * 780) + " ms"; onReleased: function(v) { root.set("longDelayTime", v) } }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        Knob { label: "Feedback"; defaultValue: 0.32; value: root.num("longDelayFeedback", 0.32); inputMin: 8; inputMax: 80
               readout: Math.round(8 + live * 72) + "%"; onReleased: function(v) { root.set("longDelayFeedback", v) } }
        Knob { label: "Tail Tone"; defaultValue: 0.45; value: root.num("longDelayTone", 0.45)
               readout: live < 0.34 ? "Dark" : live > 0.66 ? "Bright" : "Warm"; onReleased: function(v) { root.set("longDelayTone", v) } }
      }
      Eng { anchors.horizontalCenter: parent.horizontalCenter; text: "Delay stays separate from the room"; tracking: 0.06 }
    }
  }
  Component {
    id: pitchUnit
    Column {
      spacing: Style.space(8)
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        Knob {
          label: "Pitch"; defaultValue: 0.5
          value: (root.num("pitch", 0) + 12) / 24
          readout: root.semis(live * 24 - 12)
          inputMin: -12; inputMax: 12; inputDecimals: 1; inputUnit: "st"
          onMoved: function(v) { root.set("pitch", Math.round((v * 24 - 12) * 2) / 2) }
          onReleased: function(v) { root.set("pitch", Math.round((v * 24 - 12) * 2) / 2) }
        }
        Knob {
          label: "Formant"; defaultValue: 0.5
          value: (root.num("formant", 0) + 12) / 24
          readout: root.semis(live * 24 - 12)
          inputMin: -12; inputMax: 12; inputDecimals: 1; inputUnit: "st"
          onMoved: function(v) { root.set("formant", Math.round((v * 24 - 12) * 2) / 2) }
          onReleased: function(v) { root.set("formant", Math.round((v * 24 - 12) * 2) / 2) }
        }
        Knob {
          label: "Doubler"; defaultValue: 0.35
          value: root.num("doublerMix", 0.35)
          readout: Math.round(live * 100) + "%"
          onReleased: function(v) { root.set("doublerMix", v) }
        }
      }
      Push { text: "Doubler Send"; on: !!root.m.doubler; enabled: !!root.svc
             onClicked: root.set("doubler", !root.m.doubler) }
      Eng { text: "Doubler is a parallel corrected/delayed vocal aux"; tracking: 0.06 }
      Push { text: "Harmony Voices"; hint: "Layer up to four voices above or below your lead."; on: !!root.m.harmony; enabled: !!root.svc
             onClicked: root.set("harmony", !root.m.harmony) }
      Column {
        visible: !!root.m.harmony; width: parent.width; spacing: Style.space(5)
        Flow {
          width: parent.width; spacing: Style.space(4)
          Repeater {
            model: ['fixed','scale','chord']
            delegate: Push { required property string modelData; text: modelData; on: root.m.harmonyMode === modelData
              onClicked: root.svc.setSettings({harmonyMode:modelData,harmonyPreset:'custom'}) }
          }
        }
        Flow {
          width: parent.width; spacing: Style.space(4)
          Repeater {
            model: [ ['gospel',[4,7,10,12],[.32,.24,.14,.1]], ['choir',[-12,-5,4,7],[.15,.14,.2,.16]],
                     ['gang',[0,0,0,0],[.22,.2,.17,.15]], ['whisper',[12,7,5,-12],[.09,.06,.08,.05]] ]
            delegate: Push {
              required property var modelData
              text: modelData[0]; on: root.m.harmonyPreset === modelData[0]
              onClicked: {
                let patch = {harmonyPreset:modelData[0], harmonyMode:modelData[0]==='gang' ? 'fixed':'scale'}
                for(let i=1;i<=4;i++) {
                  patch['harmonyInterval'+i] = modelData[1][i-1]
                  patch['harmonyMix'+(i===1?'':i)] = modelData[2][i-1]
                  patch['harmonyDelay'+i] = i*(modelData[0]==='gang'?12:7)
                }
                root.svc.setSettings(patch)
              }
            }
          }
        }
        Repeater {
          model: 4
          delegate: Row {
            id: harmonyStrip
            required property int index
            property int voice: index+1
            spacing: Style.space(12)
            function patch(field, value) { let p = {harmonyPreset:'custom'}; p[field] = value; root.svc.setSettings(p) }
            Eng { text: 'V'+harmonyStrip.voice; anchors.verticalCenter: parent.verticalCenter }
            Knob { property string field: 'harmonyInterval'+harmonyStrip.voice
              label:'Shift'; inputMin:-12; inputMax:12; enabled:root.m.harmonyMode!=='chord'; opacity: enabled?1:.4
              value:(12+root.num(field,0))/24; readout: !enabled ? 'Chord' : (harmonyStrip.voice===1 && live===.5 && root.m.harmonyMode==='scale' ? 'Auto' : Math.round(live*24-12)+' st')
              onReleased: function(v) { harmonyStrip.patch(field,Math.round(v*24-12)) } }
            Knob { property string field: 'harmonyMix'+(harmonyStrip.voice===1?'':harmonyStrip.voice)
              label:'Mix'; value:root.num(field,0); readout:Math.round(live*100)+'%'
              onReleased: function(v) { harmonyStrip.patch(field,v) } }
            Knob { property string field: 'harmonyDelay'+harmonyStrip.voice
              label:'Delay'; inputMax:500; value:root.num(field,0)/500; readout:Math.round(live*500)+' ms'
              onReleased: function(v) { harmonyStrip.patch(field,Math.round(v*500)) } }
          }
        }
      }
      Rectangle { width: parent.width; height: 1; color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.10) }
      Push { text: "Correction"; on: !!root.m.autoTune; enabled: !!root.svc
             onClicked: root.set("autoTune", !root.m.autoTune) }
      Row {
        visible: !!root.m.autoTune && !!root.svc
        width: parent.width; spacing: Style.space(8)
        SafeText { text: root.svc && root.svc.pitchConfidence > 0.2 ? "In " + root.pitchNote(root.svc.pitchHz) + "  →  " + root.pitchNote(root.svc.mic.targetNote || 0) + "  →  " + root.pitchNote(root.svc.correctedPitchHz) : "Listening for a note"; color: root.fg; font.family: root.fontFamily; font.pixelSize: Style.font.caption; anchors.verticalCenter: parent.verticalCenter }
        SafeText { text: root.svc ? Math.round(root.svc.pitchConfidence * 100) + "%" : ""; color: root.dim; font.family: root.fontFamily; font.pixelSize: Style.font.caption; anchors.verticalCenter: parent.verticalCenter }
      }
      Rectangle {
        width: parent.width; height: Style.space(8); visible: !!root.m.autoTune
        color: Qt.rgba(root.fg.r,root.fg.g,root.fg.b,.1)
        readonly property real target: root.svc && root.svc.mic.targetNote || 0
        readonly property real cents: target && root.svc.correctedPitchHz > 0 ? 1200*Math.log2(root.svc.correctedPitchHz/target) : 0
        Rectangle { width: 1; height: parent.height; x: parent.width/2; color: root.dim }
        Rectangle { width: Style.space(4); height: parent.height; visible: parent.target > 0
          x: (parent.width-width)*Math.max(0,Math.min(1,.5+parent.cents/100)); color: root.accent }
      }
      Flow {
        visible: !!root.m.autoTune; width: parent.width; spacing: Style.space(6)
        Repeater {
          model: [['Attack','tuneAttackMs',0,200],['Release','tuneReleaseMs',0,500],['LFO','tuneVibrato',0,1],['Throat','tuneThroatLength',-6,6]]
          delegate: Knob {
            required property var modelData
            label: modelData[0]; inputMin: modelData[2]; inputMax: modelData[3]
            value: (root.num(modelData[1],0)-inputMin)/(inputMax-inputMin)
            defaultValue: -inputMin/(inputMax-inputMin)
            inputDecimals: inputMax > 10 ? 0 : 2
            readout: inputMax > 10 ? (live ? Math.round(live*inputMax)+'ms' : 'Auto') : (inputMin+live*(inputMax-inputMin)).toFixed(2)+' st'
            onReleased: function(v) { root.set(modelData[1], inputMin+v*(inputMax-inputMin)) }
          }
        }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        visible: !!root.m.autoTune
        Knob {
          visible: !root.m.tuneMode && !root.m.tuneAttackMs
          label: "Retune"; defaultValue: 0.5
          value: root.num("autoTuneSpeed", 0.5)
          readout: (root.retuneMs(live) >= 10 ? Math.round(root.retuneMs(live)) : root.retuneMs(live).toFixed(1)) + "ms"
          valueToInput: function(v) { return root.retuneMs(v) }
          inputToValue: function(ms) { return Math.log(Math.max(2, Math.min(200, ms)) / 200) / Math.log(0.01) }
          inputDecimals: 1; inputUnit: "ms"
          onReleased: function(v) { root.set("autoTuneSpeed", v) }
        }
        Knob {
          label: "Amount"; defaultValue: 1.0
          value: root.num("autoTuneAmount", 1.0)
          readout: Math.round(live * 100) + "%"
          onReleased: function(v) { root.set("autoTuneAmount", v) }
        }
      }
      Flow {
        width: parent.width; spacing: Style.space(4); visible: !!root.m.autoTune
        Repeater {
          model: ["Classic", "Natural", "Studio", "Melodic", "Trap", "Hard Lock", "Experimental"]
          delegate: Push { required property int index; required property var modelData; text: modelData
            on: root.num("tuneMode", 0) === index; onClicked: root.svc.setSettings({tuneMode:index, tuneAttackMs:0, tuneReleaseMs:0,
              tuneVibrato:index === 6 ? .45 : 0}) }
        }
      }
      Flow {
        width: parent.width
        spacing: Style.space(4)
        visible: !!root.m.autoTune
        Repeater {
          model: root.svc ? root.svc.tuneScaleOptions : []
          delegate: Push {
            required property var modelData
            text: modelData
            on: root.tuneScaleSelection === modelData
            enabled: !!root.svc
            onClicked: root.setTuneScale(modelData)
          }
        }
      }
      Eng { visible: !!root.m.autoTune; text: "Key and scale outline the piano notes in tune"; tracking: 0.05 }
      Row {
        width: parent.width
        spacing: Style.space(4)
        visible: !!root.m.autoTune
        Knob { label: "Humanize"; value: root.num("autoTuneHumanize", 0); readout: Math.round(live * 100) + "%"; onReleased: function(v) { root.set("autoTuneHumanize", v) } }
        Knob { label: "Vibrato"; value: root.num("autoTuneVibrato", 0); readout: Math.round(live * 100) + "%"; onReleased: function(v) { root.set("autoTuneVibrato", v) } }
        Knob { label: "Natural"; value: root.num("naturalTune", 0); readout: Math.round(live * 100) + "%"; onReleased: function(v) { root.set("naturalTune", v) } }
        Knob { label: "Formants"; value: root.num("formantPreserve", 0); readout: Math.round(live * 100) + "%"; onReleased: function(v) { root.set("formantPreserve", v) } }
      }
      Flow {
        width: parent.width
        spacing: Style.space(4)
        visible: !!root.m.autoTune
        Repeater {
          model: root.svc ? root.svc.tuneKeyOptions : []
          delegate: Push {
            required property var modelData
            text: modelData
            on: root.tuneKeySelection === modelData
            enabled: !!root.svc
            onClicked: root.setTuneKey(modelData)
          }
        }
      }
      Item {
        width: parent.width
        height: Style.space(86)
        visible: !!root.m.autoTune
        Row {
          id: whiteKeys
          anchors.fill: parent
          spacing: Style.space(1)
          Repeater {
            model: ["c", "d", "e", "f", "g", "a", "b"]
            delegate: PianoKey {
              required property var modelData
              note: modelData
              accidental: false
              guide: root.tuneNoteInScale(note)
              on: root.tuneNoteAllowed(note)
              width: (whiteKeys.width - whiteKeys.spacing * 6) / 7
              height: whiteKeys.height
              onPicked: root.toggleTuneNote(note)
            }
          }
        }
        Repeater {
          model: [{ note: "c#", at: 1 }, { note: "d#", at: 2 }, { note: "f#", at: 4 },
                  { note: "g#", at: 5 }, { note: "a#", at: 6 }]
          delegate: PianoKey {
            required property var modelData
            readonly property real whiteWidth: parent.width / 7
            note: modelData.note
            accidental: true
            guide: root.tuneNoteInScale(note)
            on: root.tuneNoteAllowed(note)
            width: whiteWidth * 0.58
            height: parent.height * 0.62
            x: modelData.at * whiteWidth - width / 2
            z: 2
            onPicked: root.toggleTuneNote(note)
          }
        }
      }
      KeyDetect {
        visible: !!root.m.autoTune
        onKeyConfirmed: function(key, mode) {
          root.svc.setSettings({autoTuneKey:key.replace('♯','#').toLowerCase(), autoTuneScale:mode, autoTuneNotes:[]})
        }
      }
      Row {
        width: parent.width
        visible: !!root.m.autoTune
        spacing: Style.space(6)
        Eng {
          width: parent.width - useScale.width - parent.spacing
          anchors.verticalCenter: parent.verticalCenter
          text: root.tuneNoteSelection.length
                ? "Custom latch · " + root.tuneNoteSelection.length + " notes enabled"
                : "Following " + root.tuneKeySelection.toUpperCase() + " " + root.tuneScaleSelection
          tracking: 0.05
        }
        Push {
          id: useScale
          text: "Use key + scale"
          visible: root.tuneNoteSelection.length > 0
          enabled: !!root.svc
          onClicked: root.useTuneScale()
        }
      }
    }
  }

  Component {
    id: eqUnit
    Column {
      spacing: Style.space(7)
      Item {
        width: parent.width
        height: Style.space(22)
        Eng { text: "EQ preset"; anchors.verticalCenter: parent.verticalCenter }
        Push {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          text: root.activeEqPreset === "custom" ? "Custom ▾" : (root.eqPresets.filter(function(p) { return p.key === root.activeEqPreset })[0] || { label: "Custom" }).label + " ▾"
          on: root.showEqPresets
          enabled: !!root.svc
          onClicked: root.showEqPresets = !root.showEqPresets
        }
      }
      Flow {
        width: parent.width
        spacing: Style.space(4)
        visible: root.showEqPresets
        Repeater {
          model: root.eqPresets
          delegate: Push {
            required property var modelData
            text: modelData.label
            on: root.activeEqPreset === modelData.key
            enabled: !!root.svc
            onClicked: { root.applyEqPreset(modelData.key); root.showEqPresets = false }
          }
        }
      }
      // The response of the filters that are really running, one point per
      // pixel, with a dot per band — selecting a band is a click where you are
      // already looking rather than a trip to a list.
      Canvas {
        id: curve
        width: parent.width
        height: Style.space(78)
        property string key: JSON.stringify(root.eqBands) + "|" + root.eqSel
        onKeyChanged: requestPaint()
        onWidthChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          var w = width, h = height, mid = h / 2, range = 18
          function px(f) { return root.freqToPos(f) * w }
          function py(d) { return mid - Math.max(-range, Math.min(range, d)) / range * (h / 2 - 3) }
          ctx.strokeStyle = Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.07)
          ctx.lineWidth = 1
          var gl = [50, 100, 200, 500, 1000, 2000, 5000, 10000]
          for (var g = 0; g < gl.length; g++) { ctx.beginPath(); ctx.moveTo(px(gl[g]), 0); ctx.lineTo(px(gl[g]), h); ctx.stroke() }
          ctx.strokeStyle = Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.20)
          ctx.beginPath(); ctx.moveTo(0, mid); ctx.lineTo(w, mid); ctx.stroke()
          ctx.strokeStyle = "#e2b969"
          ctx.lineWidth = 2
          ctx.beginPath()
          for (var i = 0; i <= w; i++) {
            var y = py(root.eqCurveDb(root.posToFreq(i / w)))
            if (i === 0) ctx.moveTo(i, y); else ctx.lineTo(i, y)
          }
          ctx.stroke()
          for (var b = 0; b < root.eqBands.length; b++) {
            var bd = root.eqBands[b]
            if (!bd || bd.on === false) continue
            var bx = px(bd.freq), by = py(root.eqGainless[bd.type] ? 0 : bd.gain)
            ctx.beginPath(); ctx.arc(bx, by, b === root.eqSel ? 5 : 3.5, 0, 2 * Math.PI)
            if (b === root.eqSel) { ctx.fillStyle = root.accent; ctx.fill()
                                    ctx.strokeStyle = root.fg; ctx.lineWidth = 1; ctx.stroke() }
            else { ctx.strokeStyle = Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.55); ctx.lineWidth = 1.5; ctx.stroke() }
          }
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          property int picked: -1
          property point start
          preventStealing: picked >= 0
          onPressed: function(mouse) {
            start = Qt.point(mouse.x, mouse.y)
            // Pick the nearest band on the horizontal axis: the curve is the
            // band list, so clicking near one selects it.
            var best = -1, bestD = 1e9
            for (var b = 0; b < root.eqBands.length; b++) {
              var d = Math.abs(root.freqToPos(root.eqBands[b].freq) * width - mouse.x)
              if (d < bestD) { bestD = d; best = b }
            }
            picked = bestD < Style.space(40) ? best : -1
            if (picked >= 0) root.eqSel = picked
          }
          onCanceled: picked = -1
          onReleased: function(mouse) {
            var i = picked; picked = -1
            if (i < 0 || i >= root.eqBands.length || Math.hypot(mouse.x-start.x,mouse.y-start.y) < 3) return
            var bands = JSON.parse(JSON.stringify(root.eqBands))
            bands[i].freq = Math.round(root.posToFreq(Math.max(0, Math.min(1, mouse.x/width))))
            if (!root.eqGainless[bands[i].type]) bands[i].gain = Math.max(-18,Math.min(18,18*(height/2-mouse.y)/(height/2-3)))
            root.set("eq", bands)
          }
          onDoubleClicked: if (root.eqSel < root.eqBands.length) root.eqSet(root.eqSel,"gain",0)
          onWheel: function(wheel) {
            var band = root.eqBands[root.eqSel]
            if (!band || root.eqQless[band.type]) { wheel.accepted = false; return }
            root.eqSet(root.eqSel,"q", Math.max(0.1, Math.min(10, band.q + Math.sign(wheel.angleDelta.y)*0.1)))
          }
        }
      }
      Row {
        width: parent.width
        spacing: Style.space(5)
        Eng { text: "Pre / post spectrum"; anchors.verticalCenter: parent.verticalCenter }
        Push { id: spectrumFreeze; text: checked ? "Frozen" : "Freeze"; property bool checked: false; on: checked; onClicked: checked = !checked }
      }
      Canvas {
        id: spectrumCanvas
        width: parent.width
        height: Style.space(42)
        property var heldPre: []
        property var heldPost: []
        property var peak: []
        property string key: root.svc ? JSON.stringify(root.svc.preSpectrum) + JSON.stringify(root.svc.postSpectrum) : ""
        onKeyChanged: if (!spectrumFreeze.checked) requestPaint()
        onWidthChanged: requestPaint()
        Connections { target: spectrumFreeze; function onCheckedChanged() { spectrumCanvas.requestPaint() } }
        Component.onCompleted: requestPaint()
        onPaint: {
          var ctx = getContext("2d"); ctx.reset(); var w=width,h=height
          if (!spectrumFreeze.checked && root.svc) { heldPre=root.svc.preSpectrum.slice(0); heldPost=root.svc.postSpectrum.slice(0) }
          var count=Math.min(heldPre.length,heldPost.length); if (!count) return
          for(var i=0;i<count;i++) {
            var db=20*Math.log10(Math.max(1e-5,heldPre[i])); var db2=20*Math.log10(Math.max(1e-5,heldPost[i]))
            var y=Math.max(1,Math.min(h-1,h-(db+72)/72*h)); var y2=Math.max(1,Math.min(h-1,h-(db2+72)/72*h))
            peak[i]=Math.min(peak[i]||h,Math.min(y,y2))
            var hz=Math.max(20,(i*4+2)*(root.svc ? root.svc.rate : 48000)/256)
            var x=Math.max(0,Math.min(w,Math.log(hz/20)/Math.log(1000)*w))
            ctx.strokeStyle=Qt.rgba(root.accent.r,root.accent.g,root.accent.b,0.42);ctx.beginPath();ctx.moveTo(x,h);ctx.lineTo(x,y);ctx.stroke()
            ctx.strokeStyle="#e2b969";ctx.beginPath();ctx.moveTo(x,h);ctx.lineTo(x,y2);ctx.stroke()
            ctx.fillStyle=Qt.rgba(root.fg.r,root.fg.g,root.fg.b,0.7);ctx.fillRect(x,peak[i],2,1)
          }
        }
      }
      Eng {
        width: parent.width
        text: root.svc ? "NR " + root.svc.noiseReductionDb.toFixed(1) + " dB · comp " + root.svc.compressorReductionDb.toFixed(1) +
              " dB · de-ess " + root.svc.deEsserReductionDb.toFixed(1) + " dB · speech " + Math.round(root.svc.speechProbability * 100) + "%" : ""
        tracking: 0.02
      }
      Item {
        width: parent.width
        height: Style.space(10)
        Row {
          width: parent.width
          Repeater {
            model: ["20", "200", "1k", "5k", "20k"]
            delegate: Item {
              required property var modelData
              width: parent.width / 5
              height: Style.space(10)
              Eng { text: modelData; tracking: 0.08 }
            }
          }
        }
      }
      Flow {
        width: parent.width
        spacing: Style.space(4)
        Repeater {
          model: root.eqBands.length
          delegate: Push {
            required property int index
            text: String(index + 1)
            on: root.eqSel === index
            enabled: !!root.svc
            onClicked: root.eqSel = index
          }
        }
        Push { text: "+"; enabled: !!root.svc && root.eqBands.length < 8; onClicked: root.eqAdd() }
        Push { text: "−"; enabled: !!root.svc && root.eqBands.length > 0; onClicked: root.eqRemove(root.eqSel) }
      }
      Flow {
        width: parent.width
        spacing: Style.space(4)
        visible: root.eqSel < root.eqBands.length
        Repeater {
          model: root.svc ? root.svc.eqTypeOptions : []
          delegate: Push {
            required property var modelData
            text: root.eqTypeLabels[modelData] || modelData
            on: root.eqSel < root.eqBands.length && (root.eqBands[root.eqSel].type || "bell") === modelData
            enabled: !!root.svc
            onClicked: root.eqSet(root.eqSel, "type", modelData)
          }
        }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(4)
        visible: root.eqSel < root.eqBands.length
        Knob {
          label: "Freq"; defaultValue: root.freqToPos(1000)
          value: root.eqSel < root.eqBands.length ? root.freqToPos(root.eqBands[root.eqSel].freq) : 0.5
          readout: root.hz(root.posToFreq(live))
          onReleased: function(v) { root.eqSet(root.eqSel, "freq", Math.round(root.posToFreq(v))) }
        }
        Knob {
          label: "Gain"; defaultValue: 0.5
          visible: root.eqSel < root.eqBands.length && !root.eqGainless[root.eqBands[root.eqSel].type]
          value: root.eqSel < root.eqBands.length ? (root.eqBands[root.eqSel].gain + 18) / 36 : 0.5
          readout: root.db(live * 36 - 18)
          onReleased: function(v) { root.eqSet(root.eqSel, "gain", Math.round((v * 36 - 18) * 2) / 2) }
        }
        Knob {
          label: "Q"; defaultValue: (0.707 - 0.1) / 9.9
          visible: root.eqSel < root.eqBands.length && !root.eqQless[root.eqBands[root.eqSel].type]
          value: root.eqSel < root.eqBands.length ? (root.eqBands[root.eqSel].q - 0.1) / 9.9 : 0.06
          readout: (0.1 + live * 9.9).toFixed(2)
          onReleased: function(v) { root.eqSet(root.eqSel, "q", 0.1 + v * 9.9) }
        }
      }
    }
  }

  // ---- bar icon ----------------------------------------------------------
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // Muted is the state worth a colour: it is the one that silently costs you
    // the first half of a sentence.
    text: root.muted ? "" : ""
    active: root.muted || root.live
    useActiveColor: true
    // barForeground follows a transparent bar's wallpaper-aware text color;
    // the theme foreground (root.fg) is for the opaque popup rack.
    activeColor: root.muted ? Commons.Color.urgent : root.barForeground
    tooltipText: (!root.connected && root.svc && root.svc.setupError ? root.svc.setupError
                : root.muted ? "Microphone muted"
                : root.live ? "Microphone in use"
                            : "Microphone effects") + " · right-click: mute"
    WheelHandler {
      acceptedModifiers: Qt.ControlModifier
      onWheel: function(event) {
        var choices = root.channelPresets
        if (!choices.length) return
        var i = root.channelPresetIndex() + (event.angleDelta.y < 0 ? 1 : -1)
        root.applyMicPreset(choices[(i + choices.length) % choices.length].key)
      }
    }
    onPressed: function(b) {
      if (b === Qt.RightButton && root.svc) root.svc.toggleMuted()
      else root.toggle()
    }
  }

  onOpenedChanged: {
    if (!opened) browser.visible = false
    if (!svc) return
    svc.setMeter(opened)            // the real mic opens only while we are looking
    if (opened) svc.refresh()
  }
  // The popup can open before the independently loaded service finishes
  // connecting. Re-assert the request when it arrives, otherwise that first
  // opening is permanently meterless until the user closes and reopens it.
  onSvcChanged: if (opened && svc) { svc.setMeter(true); svc.refresh() }

  // ---- the rack ----------------------------------------------------------
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    // The audio rack has grown into a proper processor; give its controls the
    // breathing room of a desktop plugin rather than the compact camera card.
    contentWidth: panel.fittedContentWidth(Style.space(540))
    contentHeight: panel.fittedContentHeight(rackFrame.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.userClose()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        // Transforms do not contribute to QML's layout size. This wrapper
        // reports the scaled height so tall units still scroll correctly.
        Item {
          id: rackFrame
          width: parent.width
          implicitHeight: rack.implicitHeight * root.popupScale
          height: implicitHeight
          Column {
            id: rack
            width: parent.width / root.popupScale
            scale: root.popupScale
            transformOrigin: Item.TopLeft

            // -- source ----------------------------------------------------
            RackUnit {
            Item {
              width: parent.width
              height: root.rowH
              Led { id: srcLed; on: root.connected; tint: root.muted ? "#de9562" : root.accent
                    anchors.verticalCenter: parent.verticalCenter }
              Eng { anchors.left: srcLed.right; anchors.leftMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.svc ? root.svc.outputLabel : "Microphone Effects"; tracking: 0.24; color: root.fg }
              SafeText {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: !root.connected ? (root.svc && root.svc.setupError ? "BUILD FAILED" : "STARTING")
                      : root.svc && root.svc.source && root.svc.source.description
                      ? String(root.svc.source.description).slice(0, 22) : "—"
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                font.capitalization: Font.AllUppercase
              }
            }
          }

          // -- routing ---------------------------------------------------
          RackUnit {
            pad: Style.space(6)
            Item {
              width: parent.width
              height: root.rowH
              Row {
                anchors.fill: parent
                spacing: Style.space(7)
                Eng { text: "Route"; width: Style.space(42); anchors.verticalCenter: parent.verticalCenter }
                SafeText {
                  width: parent.width - Style.space(42) - routeToggle.width - parent.spacing * 2
                  anchors.verticalCenter: parent.verticalCenter
                  text: root.sourceLabel(root.svc ? root.svc.source : null)
                        + "  →  " + (root.svc ? root.svc.outputLabel : "Microphone Effects")
                  color: root.fg
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  elide: Text.ElideMiddle
                }
                Eng {
                  id: routeToggle
                  width: Style.space(16)
                  anchors.verticalCenter: parent.verticalCenter
                  text: root.routingExpanded ? "⌃" : "⌄"
                  color: root.dim
                }
              }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.routingExpanded = !root.routingExpanded
              }
            }
            Row {
              visible: root.routingExpanded
              width: parent.width
              height: root.rowH
              spacing: Style.space(8)
              Eng { text: "Input"; width: Style.space(56); anchors.verticalCenter: parent.verticalCenter }
              ComboBox {
                id: inputPick
                width: parent.width - Style.space(64)
                height: parent.height
                enabled: !!root.svc
                model: root.inputOptions
                textRole: "label"
                currentIndex: root.inputOptionIndex()
                onActivated: function(index) { if (root.svc) root.svc.selectSource(String(root.inputOptions[index].value)) }
                contentItem: SafeText {
                  leftPadding: Style.space(7)
                  rightPadding: Style.space(20)
                  verticalAlignment: Text.AlignVCenter
                  text: inputPick.displayText
                  color: root.fg
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  elide: Text.ElideRight
                }
                indicator: SafeText {
                  x: inputPick.width - width - Style.space(7)
                  anchors.verticalCenter: parent.verticalCenter
                  text: "⌄"
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }
                background: Rectangle {
                  color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.055)
                  border.width: 1
                  border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, inputPick.activeFocus ? 0.44 : 0.17)
                }
                delegate: ItemDelegate {
                  required property var modelData
                  required property int index
                  width: inputPick.width
                  height: root.rowH
                  contentItem: SafeText {
                    leftPadding: Style.space(7)
                    verticalAlignment: Text.AlignVCenter
                    text: (modelData.user ? "★  " : "•  ") + modelData.label
                    color: root.fg
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    elide: Text.ElideRight
                  }
                  highlighted: inputPick.highlightedIndex === index
                  background: Rectangle { color: parent.highlighted ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18) : "transparent" }
                }
                popup: Popup {
                  y: inputPick.height
                  width: inputPick.width
                  implicitHeight: contentItem.implicitHeight
                  padding: 1
                  contentItem: ListView {
                    clip: true
                    implicitHeight: Math.min(contentHeight, root.rowH * 6)
                    model: inputPick.popup.visible ? inputPick.delegateModel : null
                    currentIndex: inputPick.highlightedIndex
                    ScrollIndicator.vertical: ScrollIndicator { }
                  }
                  background: Rectangle {
                    color: root.menuSurface
                    border.width: 1
                    border.color: root.accent
                  }
                }
              }
            }
            Row {
              visible: root.routingExpanded
              width: parent.width
              height: root.rowH
              spacing: Style.space(8)
              Eng { text: "Vocal"; width: Style.space(56); anchors.verticalCenter: parent.verticalCenter }
              Row {
                height: parent.height
                spacing: Style.space(5)
                Push {
                  text: "Both"
                  on: root.svc ? root.svc.micChannel === "mono" : true
                  enabled: !!root.svc
                  anchors.verticalCenter: parent.verticalCenter
                  onClicked: if (root.svc) root.svc.setMicChannel("mono")
                }
                Push {
                  text: "Left"
                  on: root.svc && root.svc.micChannel === "left"
                  enabled: !!root.svc
                  anchors.verticalCenter: parent.verticalCenter
                  onClicked: if (root.svc) root.svc.setMicChannel("left")
                }
                Push {
                  text: "Right"
                  on: root.svc && root.svc.micChannel === "right"
                  enabled: !!root.svc
                  anchors.verticalCenter: parent.verticalCenter
                  onClicked: if (root.svc) root.svc.setMicChannel("right")
                }
              }
            }
            Row {
              visible: root.routingExpanded
              width: parent.width
              height: root.rowH
              spacing: Style.space(8)
              Eng { text: "Guitarix"; width: Style.space(56); anchors.verticalCenter: parent.verticalCenter }
              Push {
                id: guitarixToggle
                width: Style.space(44)
                anchors.verticalCenter: parent.verticalCenter
                text: "Mix"
                on: root.svc ? root.svc.guitarixEnabled : false
                enabled: !!root.svc
                onClicked: if (root.svc) root.svc.setGuitarixEnabled(!root.svc.guitarixEnabled)
              }
              Fader {
                width: parent.width - Style.space(56) - guitarixToggle.width - parent.spacing * 2
                height: parent.height
                enabled: !!root.svc && root.svc.guitarixEnabled
                label: "Level"
                readout: Math.round(live * 100) + "%"
                value: root.svc ? root.svc.guitarixGain : 0.5
                defaultValue: 0.5
                inputMin: 0; inputMax: 100; inputDecimals: 0
                onMoved: function(v) { if (root.svc) root.svc.setGuitarixGain(v) }
                onReleased: function(v) { if (root.svc) root.svc.setGuitarixGain(v) }
              }
            }
            Eng {
              visible: root.routingExpanded && root.svc && root.svc.guitarixEnabled && !root.svc.guitarixAvailable
              text: "Start Guitarix to add its processed output"
              tracking: 0.04
            }
            Row {
              visible: root.routingExpanded
              width: parent.width
              height: root.rowH
              spacing: Style.space(8)
              Eng { text: "Apps see"; width: Style.space(56); anchors.verticalCenter: parent.verticalCenter }
              Rectangle {
                width: parent.width - Style.space(64)
                height: parent.height
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.055)
                border.width: 1
                border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, outputName.activeFocus ? 0.44 : 0.17)
                TextInput {
                  id: outputName
                  anchors.fill: parent
                  anchors.leftMargin: Style.space(7)
                  anchors.rightMargin: Style.space(7)
                  verticalAlignment: TextInput.AlignVCenter
                  color: root.fg
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  selectByMouse: true
                  text: root.svc ? root.svc.outputLabel : "Microphone Effects"
                  onEditingFinished: {
                    var label = text.trim()
                    if (root.svc && label.length > 0 && label !== root.svc.outputLabel)
                      root.svc.setOutputLabel(label)
                  }
                }
              }
            }
            Eng {
              visible: root.routingExpanded
              text: "Changing the output name reconnects it for a moment"
              tracking: 0.04
            }
          }

          // -- meters ----------------------------------------------------
          RackUnit {
            pad: Style.space(6)
            Row {
              spacing: Style.space(9)
              Eng { text: "In"; width: Style.space(24); anchors.verticalCenter: parent.verticalCenter }
              SegMeter { level: root.svc ? Math.sqrt(root.svc.inLevel) : 0; anchors.verticalCenter: parent.verticalCenter }
              Eng { text: root.svc ? root.dbfs(root.svc.inLevel) : "—"; anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
              spacing: Style.space(9)
              Eng { text: "Out"; width: Style.space(24); anchors.verticalCenter: parent.verticalCenter }
              SegMeter { level: root.svc ? Math.sqrt(root.svc.outLevel) : 0; anchors.verticalCenter: parent.verticalCenter }
              Eng { text: root.svc ? root.dbfs(root.svc.outLevel) : "—"; anchors.verticalCenter: parent.verticalCenter }
            }
            Flow {
              width: parent.width; spacing: Style.space(12)
              Eng { text: root.svc ? root.svc.momentaryLufs.toFixed(1) + " LUFS · 400 ms" : "— LUFS" }
              Eng { text: "DSP  " + (root.svc ? root.svc.estimatedLatencyMs + " ms" : "—") }
              Eng { visible: !!root.svc && !!root.svc.clipping; text: "CLIP · reset"; color: root.accent
                TapHandler { onTapped: if (root.svc) root.svc.clearClip() }
              }
              Eng { visible: !!root.svc && !!root.svc.mic.processingFallback; text: "Classic fallback"; color: root.accent }
              Eng { visible: !!root.svc && root.svc.playbackUnderrunSamples > 0; text: "XRUN " + (root.svc ? root.svc.playbackUnderrunSamples : 0) }
            }
            Diagnostics { service: root.svc; width: parent.width }
          }

          // -- mute / monitor / level ------------------------------------
          RackUnit {
            Row {
              width: parent.width
              height: Math.max(root.rowH, controls.implicitHeight)
              spacing: Style.space(10)
              Row {
                id: controls
                spacing: Style.space(6)
                anchors.verticalCenter: parent.verticalCenter
                Push {
                  text: "Mute"; on: root.muted; hot: true
                  enabled: !!root.svc
                  onClicked: if (root.svc) root.svc.toggleMuted()
                }
                Push {
                  text: "Mon"; on: root.svc ? root.svc.listen : false
                  enabled: !!root.svc && !root.muted
                  onClicked: if (root.svc) root.svc.setListen(!root.svc.listen)
                }
              }
              Fader {
                width: parent.width - controls.implicitWidth - parent.spacing
                height: parent.height
                label: "Level"
                // Use the fader's local travel while it is held, not the
                // daemon's next state packet, so the number follows the cap.
                readout: root.db((live - 0.5) * 36) + " dB"
                value: root.num("volume", 0.5)
                defaultValue: 0.5
                inputMin: -18; inputMax: 18; inputDecimals: 1
                onMoved: function(v) { root.set("volume", v) }
                onReleased: function(v) { root.set("volume", v) }
              }
            }
          }

          // -- channel presets -------------------------------------------
          RackUnit {
            id: presetRack
            pad: Style.space(6)
            Row {
              width: parent.width
              height: root.rowH
              spacing: Style.space(5)
              Eng { text: "Preset"; width: Style.space(48); anchors.verticalCenter: parent.verticalCenter }
              ItemDelegate {
                id: presetPick; objectName: "browsePresets"
                width: parent.width - Style.space(48) - presetSave.width - presetMore.width - parent.spacing * 3
                height: parent.height; enabled: !!root.svc; padding: Style.space(6)
                readonly property var chosen: root.channelPreset(root.selectedMicPresetKey)
                onClicked: {
                  if (!browser.visible) browser.current = chosen ? chosen.group || "My presets" : "All"
                  browser.visible = !browser.visible
                }
                contentItem: SafeText {
                  text: (presetPick.chosen ? presetPick.chosen.label : "Custom settings") + (root.presetModified ? " • modified" : "")
                  rightPadding: Style.space(16); elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                  font.family: root.fontFamily; font.pixelSize: Style.font.body; color: root.fg
                }
                Eng { text: browser.visible ? "▴" : "▾"; anchors.right: parent.right; anchors.rightMargin: Style.space(6); anchors.verticalCenter: parent.verticalCenter }
                background: Rectangle { color: Qt.rgba(root.fg.r,root.fg.g,root.fg.b,.05); border.color: browser.visible || parent.activeFocus ? root.accent : Qt.rgba(root.fg.r,root.fg.g,root.fg.b,.17) }
              }
              Push {
                id: presetSave
                height: parent.height
                text: root.selectedPresetIsUser() ? "Save" : "Save as"
                enabled: !!root.svc
                onClicked: {
                  if (root.selectedPresetIsUser()) root.saveSelectedPreset()
                  else root.openPresetEditor("new")
                }
              }
              Push {
                id: presetMore
                width: root.rowH
                height: parent.height
                text: "•••"
                enabled: !!root.svc
                onClicked: presetMenu.open()
              }
            }

            PresetBrowser {
              id: browser; objectName: "presetBrowser"; width: parent.width; visible: false
              fg: root.fg; accent: root.accent; surface: root.menuSurface; family: root.fontFamily
              presets: root.channelPresets; activeKey: root.livePresetMatch; saved: libraryPrefs.collections
              onStore: function(data) { libraryPrefs.collections = data; libraryPrefs.sync() }
              onSelected: function(key) { root.applyMicPreset(key); visible = false }
              lockSong: libraryPrefs.lockSong; levelMatch: libraryPrefs.levelMatch; recent: libraryPrefs.recent
              onPreference: function(field, value) { libraryPrefs[field] = value }
              onDuplicateRequested: function(key) {
                let p = root.channelPreset(key)
                root.svc.send({cmd:'presetImport', key:'user-' + Date.now(), name:p.label.slice(0,34)+' copy',
                  settings:Object.assign({},root.m,root.libraryPatch(key))})
              }
              onPreviewRequested: function(key) {
                visible = false
                lab.expanded = true
                lab.previewPreset(Object.assign({},root.m,root.libraryPatch(key)))
              }
              onStar: function(key) { root.toggleFavourite(key) }
              onDismiss: visible = false
            }
            Popup {
              id: presetMenu
              x: presetRack.width - width - root.inset
              y: root.rowH
              width: Style.space(126)
              padding: Style.space(4)
              closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
              contentItem: ScrollView {
                clip: true
                implicitHeight: Math.min(menuColumn.implicitHeight, root.rowH * 7)
                Column {
                id: menuColumn
                width: parent.width
                spacing: Style.space(4)
                Push { width: parent.width; text: "Undo"; enabled: root.presetUndo.length > 0; onClicked: root.restorePresetHistory(root.presetUndo, root.presetRedo) }
                Push { width: parent.width; text: "Redo"; enabled: root.presetRedo.length > 0; onClicked: root.restorePresetHistory(root.presetRedo, root.presetUndo) }
                Push {
                  width: parent.width
                  text: "Save as new…"
                  onClicked: root.openPresetEditor("new")
                }
                Push {
                  width: parent.width
                  text: "Rename…"
                  enabled: root.selectedPresetIsUser()
                  onClicked: root.openPresetEditor("rename")
                }
                Push {
                  width: parent.width
                  text: {
                    var preset = root.channelPreset(root.selectedMicPresetKey)
                    return preset && preset.builtin ? "Restore built-in" : "Delete preset"
                  }
                  hot: true
                  enabled: root.selectedPresetIsUser()
                  onClicked: {
                    root.removeSelectedPreset()
                    presetMenu.close()
                  }
                }
                }
              }
              background: Rectangle {
                color: root.menuSurface
                border.width: 1
                border.color: root.accent
              }
            }

            Row {
              visible: root.presetEditorOpen
              width: parent.width
              height: root.rowH
              spacing: Style.space(5)
              Rectangle {
                width: parent.width - presetCommit.width - presetCancel.width - parent.spacing * 2
                height: parent.height
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.055)
                border.width: 1
                border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, presetName.activeFocus ? 0.44 : 0.17)
                TextInput {
                  id: presetName
                  anchors.fill: parent
                  anchors.leftMargin: Style.space(7)
                  anchors.rightMargin: Style.space(7)
                  verticalAlignment: TextInput.AlignVCenter
                  color: root.fg
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  selectByMouse: true
                  maximumLength: 40
                  text: root.presetNameDraft
                  onTextEdited: root.presetNameDraft = text
                  Keys.onReturnPressed: root.commitPresetEditor()
                  Keys.onEscapePressed: root.presetEditorOpen = false
                }
              }
              Push {
                id: presetCommit
                height: parent.height
                text: root.presetEditMode === "rename" ? "Rename" : "Create"
                enabled: !!root.svc && root.presetNameDraft.trim().length > 0
                onClicked: root.commitPresetEditor()
              }
              Push {
                id: presetCancel
                width: root.rowH
                height: parent.height
                text: "×"
                onClicked: root.presetEditorOpen = false
              }
            }
            Eng {
              visible: !!root.svc && root.svc.commandError.length > 0
              text: root.svc ? root.svc.commandError : ""
              color: "#de9562"
              tracking: 0.04
            }
          }

          // -- the rail --------------------------------------------------
          RackUnit {
            pad: Style.space(6)
            Row {
              width: parent.width
              spacing: Style.space(4)
              Push { id: simpleButton; text: "Simple"; on: !lab.expanded && !root.performanceExpanded && !root.advancedView; onClicked: { root.performanceExpanded = false; lab.expanded = false; root.advancedView = false } }
              Push { id: advancedButton; text: "Advanced"; on: !lab.expanded && !root.performanceExpanded && root.advancedView; onClicked: { root.performanceExpanded = false; lab.expanded = false; root.advancedView = true } }
              Push { id: performanceButton; text: performanceExpanded ? "Live ▾" : "Live ▸"; on: root.performanceExpanded; onClicked: { lab.expanded = false; root.performanceExpanded = !root.performanceExpanded } }
              Item { width: Math.max(0, parent.width - simpleButton.width - advancedButton.width - performanceButton.width - labButton.width - parent.spacing * 4); height: 1 }
              Push { id: labButton; text: lab.expanded ? "Mic Lab  ▾" : "Mic Lab  ▸"; on: lab.expanded; onClicked: {root.performanceExpanded = false; lab.expanded = !lab.expanded} }
            }
            MicLab {
              id: lab; objectName: "micLab"
              band: root.eqBands[root.eqSel] || null
              visible: root.opened && expanded
              width: parent.width; service: root.svc
              foreground: root.fg; accent: root.accent; fontFamily: root.fontFamily
            }
          }
          RackUnit {
            visible: performanceExpanded && !lab.expanded
            Performance {
              id: liveRack
              Component.onCompleted: { if (libraryPrefs.slotData) { try { slotPatches = JSON.parse(libraryPrefs.slotData) } catch (e) {} } }
              onSaved: function(patches) { slotPatches = patches; libraryPrefs.slotData = JSON.stringify(patches); libraryPrefs.sync() }
              onVisibleChanged: if (!visible && panelOpen) { release(); restore() }
              width: parent.width
              service: root.svc
              panelOpen: root.opened
              fg: root.fg; accent: root.accent; fontFamily: root.fontFamily
            }
          }
          RackUnit {
            visible: root.advancedView && !lab.expanded && !performanceExpanded
            Item {
              width: parent.width
              height: Style.space(12)
              Eng { text: "Signal chain"; anchors.verticalCenter: parent.verticalCenter }
              Eng { anchors.right: parent.right; text: root.engagedCount + " engaged"; anchors.verticalCenter: parent.verticalCenter }
            }
            Flow {
              width: parent.width
              spacing: Style.space(4)
              Repeater {
                model: root.chain
                delegate: StageModule {
                  width: Math.floor((parent.width - 5 * parent.spacing) / 6)
                  required property var modelData
                  stageId: modelData
                  selected: root.stage === modelData
                  engaged: root.stageOn(modelData)
                  onPicked: root.stage = modelData
                }
              }
            }
          }

          // -- the open unit ---------------------------------------------
          RackUnit {
            visible: !lab.expanded && !root.performanceExpanded
            last: true
            Item {
              width: parent.width
              height: Style.space(20)
              Eng {
                id: unitTitle
                anchors.verticalCenter: parent.verticalCenter
                text: root.advancedView ? (root.stageTitles[root.stage] || root.stage) : root.stageTitles.nr
                tracking: 0.22
                color: root.fg
              }
              Led {
                anchors.left: unitTitle.right
                anchors.leftMargin: Style.space(7)
                anchors.verticalCenter: parent.verticalCenter
                on: root.stageOn(root.advancedView ? root.stage : "nr")
              }
              Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(4)
                visible: root.advancedView
                // Reordering: shift this unit one place along the chain. The
                // rail above redraws, so where it landed is visible immediately.
                Push {
                  text: "◀"
                  enabled: !!root.svc && root.chain.indexOf(root.stage) > 0
                  onClicked: if (root.svc) root.svc.moveStage(root.stage, -1)
                }
                Push {
                  text: "▶"
                  enabled: !!root.svc && root.chain.indexOf(root.stage) < root.chain.length - 1
                  onClicked: if (root.svc) root.svc.moveStage(root.stage, 1)
                }
              }
            }
            Loader {
              width: parent.width
              sourceComponent: !root.advancedView ? nrUnit
                             : root.stage === "eq" ? eqUnit
                             : root.stage === "pitch" ? pitchUnit
                             : root.stage === "comp" ? compUnit
                             : root.stage === "enhance" ? enhanceUnit
                             : root.stage === "limit" ? limiterUnit
                             : root.stage === "gate" ? gateUnit
                             : root.stage === "nr" ? nrUnit
                             : root.stage === "deess" ? deessUnit
                             : root.stage === "fx" ? fxUnit
                             : root.stage === "verb" ? verbUnit
                             : switchUnit
            }
          }
        }
      }
      }
    }
  }
}
