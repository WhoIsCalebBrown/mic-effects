import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

Column {
  id: root
  property var service: null
  property bool panelOpen: false
  property color fg: Commons.Color.foreground
  property color accent: Commons.Color.popups.border
  property string fontFamily: Style.font.family
  property string activeSlot: ''
  property var restoreSettings: null
  property var held: null
  property bool saving: false
  property var slotPatches: ({verse:{autoLevel:true,voiceIsolation:true},chorus:{space:'hall',spaceMix:.24,doubler:true},adlib:{megaphone:true,megaphoneMix:.23,space:'echo',spaceMix:.32}})
  property int macro: 0
  readonly property bool online: !!service && service.connected
  property bool restorePending: false
  signal saved(var patches)
  spacing: Style.space(6)
  function snapshot() { return online ? Object.assign({},service.settings) : null }
  function apply(patch) { return online && service.setSettings(patch) !== false }
  function activate(name, patch) {
    if (!online || held) return false
    if (!activeSlot) restoreSettings = snapshot()
    if (!apply(Object.assign({},restoreSettings,patch))) return false
    activeSlot = name
    return true
  }
  function restore() {
    if (held && !restoreSettings) { release(); return }
    held = null
    if (restoreSettings && !apply(restoreSettings)) { restorePending = true; return }
    restorePending = false; restoreSettings = null; activeSlot = ''
  }
  function press() {
    if (held || !online) return
    held = snapshot()
    if (!apply(slotPatches.adlib)) held = null
  }
  function release() {
    if (!held) return
    if (!apply(held)) { restorePending = true; return }
    restorePending = false; held = null
  }
  function toggle(name) {
    if (saving && online) {
      let slots = Object.assign({},slotPatches)
      slots[name] = snapshot(); saved(slots); saving = false
    } else if (activeSlot === name) restore()
    else activate(name,slotPatches[name])
  }
  function modulate(v) {
    if (macro === 0) apply({space:'hall',spaceMix:.45*v,spaceShimmerAmount:v*.24,spaceDuckAmount:v*.6})
    if (macro === 1) apply({fxTube:v*.4,fxBitcrush:v*.38,fxHardClip:v*.17})
    if (macro === 2) apply({doubler:true,doublerMix:v*.5,fxMicropitch:v*.45,fxChorus:v*.19})
  }
  onPanelOpenChanged: if (!panelOpen) { saving = false; release(); restore() }
  onOnlineChanged: if (online && restorePending) { if (held) release(); restore() }
  IpcHandler {
    target: 'whoiscalebbrown.mic-effects-performance'
    function verse(): void { root.activate('verse',root.slotPatches.verse) }
    function chorus(): void { root.activate('chorus',root.slotPatches.chorus) }
    function adlibPress(): void { root.press() }
    function adlibRelease(): void { root.release() }
    function restore(): void { root.release(); root.restore() }
  }
  component Key: RackPush { fg: root.fg; accent: root.accent; fontFamily: root.fontFamily; enabled: root.online }
  Flow {
    width: parent.width; spacing: Style.space(5)
    Repeater {
      model: ['verse','chorus','adlib']
      delegate: Key {
        required property string modelData
        objectName: modelData+'Slot'; text: modelData; on: root.activeSlot===modelData
        height: Style.space(40); width: Math.floor((parent.width-2*parent.spacing)/3)
        onClicked: root.toggle(modelData)
      }
    }
    Key { text: root.saving ? 'Choose slot…' : 'Save current to'; on: root.saving; onClicked: root.saving = !root.saving }
    Key { text: 'Restore'; enabled: !!root.restoreSettings; onClicked: root.restore() }
  }
  Rectangle {
    objectName: 'adlibHold'; width: parent.width; height: Style.space(44)
    color: Qt.rgba(root.accent.r,root.accent.g,root.accent.b,root.held ? .42 : .09)
    border.color: root.accent
    SafeText { anchors.centerIn: parent; text: 'HOLD FOR AD-LIB'; color: root.fg; font.family: root.fontFamily; font.pixelSize: Style.font.body }
    MouseArea { anchors.fill: parent; onPressed: root.press(); onReleased: root.release(); onCanceled: root.release() }
  }
  Flow {
    objectName: 'macroEffect'; width: parent.width; spacing: Style.space(6)
    Repeater {
      model: ['Atmosphere','Drive','Width']
      delegate: Key { required property int index; required property string modelData; text: modelData; on: root.macro===index; onClicked: root.macro=index }
    }
    RackKnob {
      objectName: 'macroAmount'; fg: root.fg; fontFamily: root.fontFamily; label: 'Macro'
      value: !root.service ? 0 : root.macro===0 ? (root.service.settings.spaceShimmerAmount||0)/.24 : root.macro===1 ? (root.service.settings.fxTube||0)/.4 : (root.service.settings.fxMicropitch||0)/.45
      readout: Math.round(live*100)+'%'; onReleased: function(v) { root.modulate(v) }
    }
  }
}
