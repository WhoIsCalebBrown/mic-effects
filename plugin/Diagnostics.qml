import QtQuick
import qs.Commons
import qs.Commons as Commons
Column {
  id: diag
  property var service
  property bool expanded: false
  readonly property var dataBlock: service && service.mic.diagnostics || ({})
  readonly property bool profiling: !!service && !!service.settings.profileCpu
  spacing: Style.space(5)
  RackPush { text: diag.expanded ? 'Diagnostics ▾' : 'Diagnostics ▸'; on: diag.expanded; onClicked: diag.expanded = !diag.expanded }
  component Line: SafeText { width: parent.width; wrapMode: Text.Wrap; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.caption }
  Column {
    visible: diag.expanded; width: parent.width; spacing: Style.space(4)
    Flow {
      width: parent.width; spacing: Style.space(4)
      RackPush { text: 'Time stages'; on: diag.profiling; onClicked: diag.service.setSetting('profileCpu',!on) }
      RackPush { text: 'Low latency'; hint: 'Bypass buffered voice and pitch effects'; onClicked: diag.service.setSettings({studioMode:false,voiceIsolation:false,nrAlgorithm:'off',noiseGate:false,autoTune:false,harmony:false,pitch:0,formant:0,tuneThroatLength:0,doubler:false,lookaheadLimiter:false,vocoder:false}) }
    }
    Line { text: 'INPUT  '+ Number(diag.dataBlock.peakDbfs ?? -120).toFixed(1)+' dBFS  ·  JUMPS  '+(diag.dataBlock.discontinuities||0)+'  ·  XRUN samples  '+(diag.service ? diag.service.playbackUnderrunSamples : 0) }
    Line { visible: diag.profiling; text: 'DSP time  '+ Number(diag.dataBlock.blockMs||0).toFixed(3)+' ms / block' }
    Flow {
      visible: diag.profiling; width: parent.width; spacing: Style.space(6)
      Repeater {
        model: diag.dataBlock.stageUs || []
        delegate: Line { required property var modelData; width: Math.floor(parent.width/2)-parent.spacing; text: modelData.name.toUpperCase()+'  '+Number(modelData.us).toFixed(1)+' µs' }
      }
    }
  }
}
