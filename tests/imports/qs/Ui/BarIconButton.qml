import QtQuick
Item {
  property var bar
  property string text
  property bool active
  property color activeColor
  property bool useActiveColor
  property string tooltipText
  signal pressed(int b)
}
