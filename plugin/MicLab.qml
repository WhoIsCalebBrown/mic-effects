import QtQuick
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

Item {
  id: lab
  property var service: null
  property var band: null
  property color foreground: Commons.Color.foreground
  property color accent: Commons.Color.popups.border
  property string fontFamily: Style.font.family
  property bool expanded: false
  property int page: 0
  property int seconds: 10
  readonly property var steps: ['Room noise','Quiet voice','Normal voice','Loud voice','Sibilance','Keyboard']
  readonly property var prompts: [
    'Stay silent. Leave the fans running as usual.',
    'Speak softly without moving closer to the mic.',
    'Use your usual call voice. Pause between sentences.',
    'Speak as loudly as you would on a call. Do not shout.',
    'Say “Six soft sounds” a few times at normal volume.',
    'Type normally without speaking.'
  ]
  property string calibration: steps[0]
  property var ready: []
  property var invalid: ({})
  readonly property var missing: steps.filter(name => ready.indexOf(name) < 0)
  readonly property bool complete: missing.length === 0
  readonly property bool recorded: ready.indexOf(calibration) >= 0
  readonly property string guidance: complete ? 'All six takes are ready. Analysis previews changes offline.'
    : invalid[missing[0]] ? missing[0] + ': ' + invalid[missing[0]] : 'Next: record ' + missing[0] + '.'
  readonly property string directory: (Quickshell.env('XDG_RUNTIME_DIR') || '/dev/shm') + '/mic-effects-lab-' + (Quickshell.env('USER') || 'user')
  readonly property string take: directory + '/' + calibration.toLowerCase().replace(/ /g, '-') + '.raw'
  readonly property string script: decodeURIComponent(String(Qt.resolvedUrl('../scripts/mic-effects-lab')).replace(/^file:\/\//, ''))
  property string processed: ''
  property string output: ''
  property string exportInput: ''
  property string message: ''
  property string error: ''
  property string action: ''
  property bool cancelled: false
  property bool confirmClear: false
  property var response: null
  property var snapshotA: null
  property var snapshotB: null
  property var previewSettings: null
  property string summary: ''
  readonly property bool busy: action !== '' || job.running
  implicitHeight: expanded ? body.implicitHeight : 0

  function run(args, progress) {
    if (busy) return
    action = args[0]
    cancelled = false
    confirmClear = false
    response = null
    error = ''
    message = progress || ''
    job.command = ['python3', script].concat(args)
    job.running = true
  }
  function refresh() { run(['inventory', directory], 'Checking saved takes…') }
  function stop() {
    if (job.running) { cancelled = true; job.running = false }
  }
  function invalidate() {
    summary = ''; previewSettings = null; processed = ''
  }
  function capture() {
    var source = service && service.source ? service.source.name : ''
    if (!source) { message = 'Select a physical input under Route before recording.'; return }
    invalidate()
    run(['capture', take, '--seconds', String(seconds), '--source', source, '--channel', service.micChannel || 'mono'],
        'Recording ' + calibration + ' · ' + seconds + ' s')
  }
  function render(args) {
    processed = ''
    output = args[2]
    run(args, 'Preparing offline preview…')
  }
  function preview(settings) {
    render(['render',take,directory + '/preview-current.raw','--settings-json',JSON.stringify(settings)])
  }
  function solo(center, width) { render(['solo',take,directory + '/solo.raw',String(center),String(width)]) }
  function exportFile(path) { exportInput = path; exportDialog.open() }
  function play(path, loop) { run(['play',path].concat(loop ? ['--loop'] : []), loop ? 'Looping locally…' : 'Playing locally…') }
  function analyze() {
    if (!complete || busy) return
    invalidate()
    run(['recommend',directory], 'Analyzing six takes…')
  }
  function applyRecommendation(data) {
    var s = JSON.parse(JSON.stringify(service.settings || ({})))
    summary = "Room " + data.noiseFloorDb + " dBFS · headroom " + data.headroomDb + " dB · suggested input trim " + data.gainDb + " dB · S " + data.sibilantFrequency + " Hz"
    s.enabled = true; s.studioMode = true; s.deEsserCenter = data.sibilantFrequency
    s.autoLevelThreshold = (-14 - data.compressorDb) / 34
    s.noiseGate = true; s.noiseGateIntensity = Math.max(0, Math.min(1, (data.gateThresholdDb + 60) / 45))
    s.autoLevel = true; s.autoLevelRatio = Math.max(0, Math.min(1, (data.compressorRatio - 2) / 4))
    s.deEsser = true; s.deEsserIntensity = data.deEsser
    previewSettings = s
    render(['render',directory + '/normal-voice.raw',directory + '/recommendation.raw','--settings-json',JSON.stringify(s)])
  }
  Process {
    id: job
    objectName: 'labJob'
    stdout: SplitParser { onRead: function(line) {
      if (line.charAt(0) !== '{') { lab.message = line; return }
      try { lab.response = JSON.parse(line) } catch (e) { lab.error = 'Unreadable result. Check the installed Mic Lab version.' }
    } }
    stderr: SplitParser { onRead: function(line) { if (line.trim()) lab.error = line.trim() } }
    onExited: function(code) {
      var ended = lab.action
      lab.action = ''
      if (lab.cancelled) { lab.message = 'Stopped.'; lab.error = ''; return }
      if (code !== 0 || (lab.error && !lab.response)) {
        lab.error = lab.error || ({capture:'Check the input under Route and try recording again.',
          play:'Check your playback device and try again.', export:'Choose a writable folder and try again.',
          recommend:'Check the six takes and retry analysis.', inventory:'Cannot check saved takes. Reopen Mic Lab.'})[ended] || 'Preview unavailable. Verify the take and audio engine.'
        lab.message = lab.error
        return
      }
      if (ended === 'inventory') {
        if (!lab.response || !lab.response.ready) { lab.message = 'Cannot read saved takes. Reopen Mic Lab.'; return }
        lab.ready = lab.response.ready
        lab.invalid = lab.response.invalid || ({})
        lab.message = lab.invalid[lab.calibration] || ''
      } else if (ended === 'capture') {
        Qt.callLater(function() { if (lab.visible && lab.expanded) lab.refresh() })
      } else if (ended === 'recommend') {
        if (!lab.response || !lab.response.compressorRatio) { lab.message = 'Analysis returned no settings. Check the takes and retry.'; return }
        var data = lab.response
        Qt.callLater(function() { if (lab.visible && lab.expanded) lab.applyRecommendation(data) })
      } else if (ended === 'cleanup') {
        lab.ready = []; lab.invalid = ({}); lab.invalidate(); lab.message = 'Takes cleared.'
      } else if (ended === 'play') lab.message = 'Playback finished.'
      else if (['render','solo','noise-only'].indexOf(ended) >= 0) {
        lab.processed = lab.output
        lab.message = ended === 'noise-only' ? 'Removed sound ready. Some speech may remain.' : 'Preview ready. Live settings unchanged.'
      }
    }
  }
  FileDialog {
    id: exportDialog; fileMode: FileDialog.SaveFile; nameFilters: ['WAV audio (*.wav)']; defaultSuffix: 'wav'
    onAccepted: lab.run(['export',lab.exportInput,decodeURIComponent(String(selectedFile).replace(/^file:\/\//, ''))], 'Exporting…')
  }
  readonly property bool showing: visible && expanded
  onShowingChanged: {
    confirmClear = false
    if (showing) { invalidate(); ready = []; invalid = ({}); refresh() }
    else stop()
  }
  Component.onDestruction: stop()
  onCalibrationChanged: { processed = ''; message = ''; error = '' }
  component Key: RackPush {
    fg: lab.foreground; accent: lab.accent; fontFamily: lab.fontFamily
    enabled: !lab.busy
  }
  component Note: SafeText {
    width: parent.width; wrapMode: Text.Wrap; color: Qt.darker(lab.foreground, 1.35)
    font.family: lab.fontFamily; font.pixelSize: Style.font.caption
  }
  component Strip: Flow { width: parent.width; spacing: Style.space(4) }
  component Transport: Strip {
    property string path
    Key { text: 'Play'; onClicked: lab.play(parent.path,false) }
    Key { text: 'Loop'; onClicked: lab.play(parent.path,true) }
    Key { text: 'Export WAV'; onClicked: lab.exportFile(parent.path) }
  }
  Column {
    id: body; width: parent.width; spacing: Style.space(7); visible: lab.expanded
    Item {
      height: Style.space(16); width: parent.width
      Note { text: 'MIC LAB   /   LOCAL ONLY' }
      SafeText { anchors.right: parent.right; font.family: lab.fontFamily; font.pixelSize: Style.font.caption; color: lab.accent; text: lab.ready.length + ' / 6 READY' }
    }
    Strip {
      Repeater {
        model: ['Record','Compare','Listen']
        delegate: Key {
          required property int index
          required property string modelData
          text: modelData; on: lab.page === index
          onClicked: { lab.page = index; lab.confirmClear = false }
        }
      }
    }
    Grid {
      width: parent.width; columns: 3; spacing: Style.space(4)
      Repeater {
        model: lab.steps
        delegate: Key {
          required property string modelData
          width: Math.floor((parent.width - 2*parent.spacing)/3)
          text: modelData; on: lab.calibration === modelData
          onClicked: lab.calibration = modelData
          Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; visible: lab.ready.indexOf(modelData) >= 0; color: lab.accent }
        }
      }
    }
    Column {
      visible: lab.page === 0; width: parent.width; spacing: body.spacing
      Note { text: lab.prompts[lab.steps.indexOf(lab.calibration)] }
      Strip {
        Repeater {
          model: [10,15,20,30]
          delegate: Key {
            required property int modelData
            text: modelData + 's'; on: lab.seconds === modelData; onClicked: lab.seconds = modelData
          }
        }
        Key { text: lab.recorded ? 'Retake' : 'Record'; onClicked: lab.capture() }
      }
      Transport { visible: lab.recorded; path: lab.take }
      Note { text: lab.guidance }
      Strip {
        Key { objectName: 'analyzeSet'; text: 'Analyze set'; enabled: lab.complete && !lab.busy; onClicked: lab.analyze() }
        Key { text: 'Next take'; visible: !lab.complete && lab.calibration !== lab.missing[0]; onClicked: lab.calibration = lab.missing[0] }
        Key { text: lab.confirmClear ? 'Confirm clear' : 'Clear takes'; visible: lab.ready.length > 0 || Object.keys(lab.invalid).length > 0; hot: true; on: lab.confirmClear
          onClicked: { if (lab.confirmClear) lab.run(['cleanup',lab.directory]); else lab.confirmClear = true } }
        Key { visible: lab.confirmClear; text: 'Cancel'; onClicked: lab.confirmClear = false }
      }
    }
    Column {
      visible: lab.page === 1; width: parent.width; spacing: body.spacing
      Note { text: 'Save two rack settings, then preview either on the same take.' }
      Strip {
        enabled: !!lab.service && !lab.busy
        Key { text: 'Save A'; on: !!lab.snapshotA; onClicked: lab.snapshotA = JSON.parse(JSON.stringify(lab.service.settings)) }
        Key { text: 'Save B'; on: !!lab.snapshotB; onClicked: lab.snapshotB = JSON.parse(JSON.stringify(lab.service.settings)) }
      }
      Strip {
        enabled: lab.recorded && !lab.busy && !!lab.service
        Key { text: 'Preview A'; enabled: !!lab.snapshotA; onClicked: lab.preview(lab.snapshotA) }
        Key { text: 'Preview B'; enabled: !!lab.snapshotB; onClicked: lab.preview(lab.snapshotB) }
        Key { text: 'Current'; onClicked: lab.preview(lab.service.settings) }
      }
    }
    Column {
      visible: lab.page === 2; width: parent.width; spacing: body.spacing
      Note { text: 'Isolate part of the selected take. Nothing is sent to the call.' }
      Strip {
        enabled: lab.recorded && !lab.busy && !!lab.service
        Key { text: 'EQ band'; enabled: !!lab.band; onClicked: lab.solo(lab.band.freq, lab.band.freq / lab.band.q) }
        Key { text: 'S range'; onClicked: lab.solo(lab.service.settings.deEsserCenter || 5200, lab.service.settings.deEsserBandwidth || 4000) }
        Key { text: 'Removed noise'; enabled: !!lab.service && lab.service.settings.enabled !== false && !!lab.service.settings.voiceIsolation && lab.service.settings.nrAlgorithm !== 'off'
          onClicked: lab.render(['noise-only',lab.take,lab.directory + '/noise-residual.raw','--settings-json',JSON.stringify(lab.service.settings)]) }
      }
    }
    Note { visible: lab.page !== 0 && !lab.recorded; text: 'Record ' + lab.calibration + ' first or select a completed take.' }
    Key { visible: !!lab.error && !lab.busy; text: 'Recheck takes'; onClicked: lab.refresh() }
    Note { visible: !!lab.summary; text: lab.summary }
    Note { visible: !!text; color: lab.error ? lab.accent : lab.foreground; text: lab.message }
    Key { visible: lab.busy && lab.action !== 'inventory'; enabled: !lab.cancelled; text: 'Stop'; onClicked: lab.stop() }
    Column {
      width: parent.width; visible: !!lab.processed; spacing: body.spacing
      Note { text: 'PREVIEW  /  ' + (lab.processed.endsWith('recommendation.raw') ? 'NORMAL VOICE' : lab.calibration.toUpperCase()) }
      Transport { path: lab.processed }
      Key { text: 'Apply recommendation'; visible: !!lab.previewSettings && lab.processed.endsWith('recommendation.raw'); onClicked: lab.service.setSettings(lab.previewSettings) }
    }
  }
}
