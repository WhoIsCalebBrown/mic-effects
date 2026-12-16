import QtQuick
Item {
  property var anchorItem
  property var owner
  property var bar
  property bool open
  property var focusTarget
  property real contentWidth
  property real contentHeight
  function fittedContentWidth(w) {return Math.min(480,w)}
  function fittedContentHeight(h) {return Math.min(640,h)}
  width: contentWidth
  height: contentHeight
}
