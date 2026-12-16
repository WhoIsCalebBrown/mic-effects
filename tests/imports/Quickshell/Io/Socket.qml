import QtQuick
import Quickshell

Item {
  property string path: ""
  property bool connected: false
  property var parser: null
  signal connectionStateChanged()
  signal error(string message)

  onConnectedChanged: {
    if (connected && !Quickshell.socketAvailable) connected = false
    connectionStateChanged()
  }
  property string lastWrite: ""
  function write(message) { lastWrite = message }
  function flush() {}
}
