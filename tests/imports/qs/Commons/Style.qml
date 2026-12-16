pragma Singleton
import QtQuick
QtObject {
  property var font: ({family: 'monospace', body: 12, caption: 10})
  property var spacing: ({popupRowHeight: 24})
  function space(x) {return x}
  function duration(x) {return 0}
}
