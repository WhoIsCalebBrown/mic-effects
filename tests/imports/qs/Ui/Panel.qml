import QtQuick
Item {
  property string moduleName
  property string ipcTarget
  property var bar: null
  property color barForeground: 'white'
  property bool opened: false
  function setting(key, value) { return value }
}
