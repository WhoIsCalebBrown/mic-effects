import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

Item {
  id: lab
  property var service: null
  property var band: null
  property color foreground: "white"
  property color accent: "#80cbc4"
  property int seconds: 10
  property string calibration: "Room noise"
  property string message: "Nothing recorded"
  property bool expanded: false
  property var snapshotA: null
  property var snapshotB: null
  property var previewSettings: null
  property string exportInput: ""
  property var recommendation: null
  property string summary: ""
  readonly property string directory: (Quickshell.env("XDG_RUNTIME_DIR") || "/dev/shm") + "/mic-effects-lab-" + (Quickshell.env("USER") || "user")
  readonly property string take: directory + "/" + calibration.toLowerCase().replace(/[^a-z]+/g, "-") + ".raw"
  readonly property string processedA: directory + "/preview-a.raw"
  readonly property string processedB: directory + "/preview-b.raw"
  readonly property string processedCurrent: directory + "/preview-current.raw"
  property string processed: processedCurrent
  property string script: decodeURIComponent(String(Qt.resolvedUrl("../scripts/mic-effects-lab")).replace(/^file:\/\//, ""))
  implicitHeight: expanded ? column.implicitHeight : toggle.implicitHeight
  implicitWidth: Math.min(parent ? parent.width : 320, 360)
  Process {
    id: job
    stdout: SplitParser { onRead: function(line) {
      lab.message = line
      if (line.charAt(0) === "{") { try { lab.recommendation = JSON.parse(line) } catch (e) { lab.message = "Recommendation parse failed" } }
    } }
    stderr: SplitParser { onRead: function(line) { lab.message = line } }
    onExited: function(code) {
      if (code !== 0) lab.message = "Lab command failed (" + code + ")"
      else if (lab.recommendation) { var r = lab.recommendation; lab.recommendation = null; Qt.callLater(function() { lab.applyRecommendation(r) }) }
    }
  }
  FileDialog { id: exportDialog; fileMode: FileDialog.SaveFile; nameFilters: ["WAV audio (*.wav)"]; defaultSuffix: "wav"
    onAccepted: lab.run(["export", lab.exportInput, decodeURIComponent(String(selectedFile).replace(/^file:\/\//, ""))]) }
  function run(args) { if (!job.running) { job.command = ["python3", script].concat(args); job.running = true } }
  function solo(center, bandwidth) {
    processed = directory + "/solo.raw"
    run(["solo", take, processed, String(center), String(bandwidth)])
  }
  function capture() {
    var source = service && service.source ? (service.source.name || "") : ""
    if (!source) { message = "Select a physical microphone source first"; return }
    run(["capture", take, "--seconds", String(seconds), "--source", source, "--channel", service.micChannel || "mono"])
    message = "Recording " + calibration + "…"
  }
  function preview(settings, input, output) {
    processed = output || processedCurrent; exportInput = processed
    run(["render", input || directory + "/normal-voice.raw", processed, "--settings-json", JSON.stringify(settings)])
  }
  function applyRecommendation(data) {
    var s = JSON.parse(JSON.stringify(service.settings || ({})))
    summary = "Room " + data.noiseFloorDb + " dBFS · headroom " + data.headroomDb + " dB · suggested input trim " + data.gainDb + " dB · S " + data.sibilantFrequency + " Hz"
    s.enabled = true; s.studioMode = true; s.deEsserCenter = data.sibilantFrequency
    s.compRatio = data.compressorRatio; s.autoLevelThreshold = (-14 - data.compressorDb) / 34
    s.noiseGate = true; s.noiseGateIntensity = Math.max(0, Math.min(1, (data.gateThresholdDb + 60) / 45))
    s.autoLevel = true; s.autoLevelRatio = Math.max(0, Math.min(1, (data.compressorRatio - 2) / 4))
    s.deEsser = true; s.deEsserIntensity = data.deEsser
    previewSettings = s
    preview(s, directory + "/normal-voice.raw", processedCurrent); message = "Recommended patch previewing offline · settings remain unchanged"
  }
  onExpandedChanged: if (!expanded && job.running) job.running = false
  onVisibleChanged: if (!visible && job.running) job.running = false
  Component.onDestruction: if (job.running) job.running = false
  Column {
    id: column; width: parent.width; spacing: Style.space(5)
    Button { id: toggle; text: lab.expanded ? "MIC LAB  ▾" : "MIC LAB  ▸"; onClicked: lab.expanded = !lab.expanded }
    Column {
      width: parent.width; spacing: Style.space(5); visible: lab.expanded
      SafeText { width: parent.width; wrapMode: Text.Wrap; text: "Record room noise, quiet/normal/loud speech, sibilance, and keyboard. Takes stay in your private runtime folder."; color: lab.foreground; opacity: .78; font.pixelSize: Style.font.caption }
      Flow {
        width: parent.width; spacing: Style.space(5)
        ComboBox { width: 150; model: ["Room noise", "Normal voice", "Quiet voice", "Loud voice", "Sibilance", "Keyboard"]; onActivated: function(i) { lab.calibration = model[i] } }
        ComboBox { width: 76; model: [10, 15, 20, 30]; onActivated: lab.seconds = Number(currentText) }
        Button { text: "Record"; enabled: !job.running; onClicked: lab.capture() }
        Button { text: "Analyze set"; enabled: !job.running; onClicked: lab.run(["recommend", lab.directory]) }
        Button { text: "Play take"; enabled: !job.running; onClicked: lab.run(["play", lab.take]) }
        Button { text: "Loop take"; enabled: !job.running; onClicked: lab.run(["play", lab.take, "--loop"]) }
        Button { text: "STOP"; enabled: job.running; onClicked: job.running = false }
        Button { text: "Export raw WAV"; enabled: !job.running; onClicked: { lab.exportInput = lab.take; exportDialog.open() } }
      }
      Flow {
        width: parent.width; spacing: Style.space(5)
        Button { text: "Save A"; enabled: !!lab.service; onClicked: lab.snapshotA = JSON.parse(JSON.stringify(lab.service.settings)) }
        Button { text: "Save B"; enabled: !!lab.service; onClicked: lab.snapshotB = JSON.parse(JSON.stringify(lab.service.settings)) }
        Button { text: "Preview A"; enabled: !!lab.snapshotA && !job.running; onClicked: lab.preview(lab.snapshotA, lab.directory + "/normal-voice.raw", lab.processedA) }
        Button { text: "Preview B"; enabled: !!lab.snapshotB && !job.running; onClicked: lab.preview(lab.snapshotB, lab.directory + "/normal-voice.raw", lab.processedB) }
        Button { text: "Preview current"; enabled: !!lab.service && !job.running; onClicked: lab.preview(lab.service.settings, lab.directory + "/normal-voice.raw", lab.processedCurrent) }
        Button { text: "Solo EQ band"; enabled: !!lab.band && !job.running; onClicked: lab.solo(lab.band.freq, lab.band.freq / lab.band.q) }
        Button { text: "Solo S range"; enabled: !!lab.service && !job.running; onClicked: lab.solo(lab.service.settings.deEsserCenter || 5200, lab.service.settings.deEsserBandwidth || 4000) }
        Button { text: "Play processed"; enabled: !job.running; onClicked: lab.run(["play", lab.processed]) }
        Button { text: "Export processed WAV"; enabled: !job.running; onClicked: { lab.exportInput = lab.processed; exportDialog.open() } }
        Button { text: "Loop processed"; enabled: !job.running; onClicked: lab.run(["play", lab.processed, "--loop"]) }
        Button { text: "Apply recommendation"; enabled: !!lab.previewSettings && !job.running && !!lab.service; onClicked: lab.service.setSettings(lab.previewSettings) }
        Button { text: "Clean takes"; enabled: !job.running; onClicked: lab.run(["cleanup", lab.directory]) }
      }
      SafeText { width: parent.width; wrapMode: Text.Wrap; text: lab.summary; visible: !!text; color: lab.foreground; font.pixelSize: Style.font.caption }
      SafeText { width: parent.width; wrapMode: Text.Wrap; text: lab.message; color: lab.accent; font.pixelSize: Style.font.caption }
    }
  }
}
