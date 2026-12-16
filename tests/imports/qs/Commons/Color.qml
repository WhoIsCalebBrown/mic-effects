pragma Singleton
import QtQuick
QtObject {
  property color foreground: 'white'
  property color urgent: 'red'
  property var popups: ({background: Qt.rgba(0,0,0,1), border: 'coral'})
}
