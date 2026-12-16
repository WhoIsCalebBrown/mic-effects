import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons

Rectangle {
  id: pb
  property color fg: Commons.Color.foreground
  property string fontFamily: Style.font.family
  property color accent: Commons.Color.popups.border
  readonly property color dim: Qt.darker(fg, 1.45)
  Accessible.role: Accessible.Button
  Accessible.name: text
  Accessible.onPressAction: if (enabled) clicked()
  activeFocusOnTab: true
  Keys.onSpacePressed: clicked()
  Keys.onReturnPressed: clicked()
  property string text: ""
  property bool on: false
  property string hint: ""
  property bool hot: false        // mute: the one control that reads as a warning
  signal clicked()
  implicitWidth: pbT.implicitWidth + Style.space(16)
  implicitHeight: Style.space(22)
  opacity: enabled ? 1 : 0.45
  color: on ? (hot ? Qt.rgba(0.87, 0.58, 0.38, 0.20) : Qt.rgba(pb.accent.r, pb.accent.g, pb.accent.b, 0.20))
            : Qt.rgba(pb.fg.r, pb.fg.g, pb.fg.b, 0.05)
  border.width: 1
  border.color: activeFocus ? fg : on ? (hot ? "#de9562" : pb.accent) : Qt.rgba(pb.fg.r, pb.fg.g, pb.fg.b, 0.16)
  SafeText {
    id: pbT
    anchors.centerIn: parent
    text: pb.text
    font.family: pb.fontFamily
    font.pixelSize: Style.font.caption
    font.capitalization: Font.AllUppercase
    color: pb.on ? (pb.hot ? "#de9562" : pb.fg) : pb.dim
  }
  MouseArea {
    anchors.fill: parent
    enabled: pb.enabled
    cursorShape: Qt.PointingHandCursor
    hoverEnabled: pb.hint.length > 0
    ToolTip.visible: containsMouse && pb.hint.length > 0
    ToolTip.text: pb.hint
    ToolTip.delay: 450
    onClicked: pb.clicked()
  }
}
