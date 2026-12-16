import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons

Item {
  id: kb
  property color fg: Commons.Color.foreground
  property string fontFamily: Style.font.family
  property string label: ""
  property string readout: ""
  property real value: 0.5           // 0..1 of its travel
  property real defaultValue: NaN
  // The readout is a direct numeric field too.  Most console controls are
  // percentages; controls with real-world units override these ranges below.
  property real inputMin: 0
  property real inputMax: 100
  property int inputDecimals: 0
  property string inputUnit: "%"
  property var valueToInput: null
  property var inputToValue: null
  signal moved(real v)
  signal released(real v)
  property real live: value
  width: Style.space(52)
  implicitHeight: dial.height + kbL.height + kbV.height + Style.space(10)
  function inputNumber() {
    var n = valueToInput ? valueToInput(live) : inputMin + live * (inputMax - inputMin)
    return Number(n).toFixed(inputDecimals)
  }
  function openInput() {
    kbEdit.text = inputNumber()
    kbEdit.forceActiveFocus()
    kbEdit.selectAll()
  }
  function acceptInput() {
    var n = Number(kbEdit.text.trim().replace(/[^0-9.+-]/g, ""))
    if (!isFinite(n)) { kbEdit.focus = false; return }
    var v = inputToValue ? inputToValue(n) : (n - inputMin) / (inputMax - inputMin)
    v = Math.max(0, Math.min(1, v))
    kb.live = v
    kb.moved(v)
    kb.released(v)
    kbEdit.focus = false
  }
  Rectangle {
    id: dial
    anchors.horizontalCenter: parent.horizontalCenter
    width: Style.space(34); height: width; radius: width / 2
    color: Qt.rgba(kb.fg.r, kb.fg.g, kb.fg.b, 0.06)
    border.width: 1
    border.color: Qt.rgba(kb.fg.r, kb.fg.g, kb.fg.b, kbArea.containsMouse || kbArea.pressed ? 0.34 : 0.18)
    Rectangle {   // pointer: 135deg of dead zone at the bottom, like a real one
      width: 2
      height: parent.height * 0.34
      radius: 1
      color: kb.fg
      x: parent.width / 2 - 1
      y: Style.space(3)
      transformOrigin: Item.Bottom
      rotation: -135 + 270 * Math.max(0, Math.min(1, kb.live))
    }
    MouseArea {
      id: kbArea
      anchors.fill: parent
      hoverEnabled: true
      preventStealing: true
      drag.filterChildren: true
      cursorShape: Qt.SizeVerCursor
      property real startY: 0
      property real startV: 0
      property real lastRelease: 0
      onPressed: function(mouse) { startY = mouse.y; startV = kb.live; kb.forceActiveFocus() }
      onPositionChanged: function(mouse) {
        if (!pressed) return
        // 140 px of travel for the full range: fine enough to place a value,
        // coarse enough to cross it in one gesture.
        var v = Math.max(0, Math.min(1, startV + (startY - mouse.y) / 140))
        kb.live = v
        kb.moved(v)
      }
      onReleased: {
        var now = Date.now()
        if (!isNaN(kb.defaultValue) && now - lastRelease < 350) {
          lastRelease = 0
          kb.live = kb.defaultValue
          kb.released(kb.defaultValue)
          return
        }
        lastRelease = now
        kb.released(kb.live)
      }
    }
  }
  SafeText {
    id: kbL
    anchors.top: dial.bottom
    anchors.topMargin: Style.space(4)
    anchors.horizontalCenter: parent.horizontalCenter
    text: kb.label
    font.family: kb.fontFamily
    font.pixelSize: Style.font.caption
    font.capitalization: Font.AllUppercase
    color: Qt.darker(kb.fg, 1.9)
  }
  Item {
    id: kbV
    anchors.top: kbL.bottom
    anchors.topMargin: Style.space(1)
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.max(kb.width, Style.space(54)); height: Style.font.caption + Style.space(4)
    SafeText {
      anchors.centerIn: parent
      visible: !kbEdit.activeFocus
      text: kb.readout
      color: kb.fg
      font.family: kb.fontFamily
      font.pixelSize: Style.font.caption
    }
    MouseArea {
      anchors.fill: parent
      visible: !kbEdit.activeFocus
      cursorShape: Qt.IBeamCursor
      onClicked: kb.openInput()
    }
    TextInput {
      id: kbEdit
      anchors.fill: parent
      visible: activeFocus
      horizontalAlignment: TextInput.AlignHCenter
      verticalAlignment: TextInput.AlignVCenter
      color: kb.fg
      font.family: kb.fontFamily
      font.pixelSize: Style.font.caption
      selectByMouse: true
      validator: RegularExpressionValidator { regularExpression: /[-+]?\d*\.?\d*/ }
      onEditingFinished: kb.acceptInput()
    }
  }
  onValueChanged: if (!kbArea.pressed) live = value
}
