import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

Flow {
  width: parent.width
  id: root
  signal keyConfirmed(string key, string mode)
  property string resultText: ""
  property string pendingKey: ""
  property string pendingMode: ""
  spacing: Style.space(6)
  FileDialog {
    id: picker
    title: "Analyze local music file"
    nameFilters: ["Audio files (*.wav *.flac *.mp3 *.ogg *.m4a)", "WAV files (*.wav)", "All files (*)"]
    onAccepted: {
      root.pendingKey = ''
      root.resultText = 'Listening offline…'
      const localPath = url => decodeURIComponent(String(url).replace(/^file:\/\//, ''))
      analyzer.command = ['python3',localPath(Qt.resolvedUrl('../scripts/mic-effects-key')),localPath(selectedFile)]
      analyzer.running = true
    }
  }
  Process {
    id: analyzer
    stdout: SplitParser {
      onRead: function(line) {
        try {
          let data = JSON.parse(line)
          if (data.error) root.resultText = data.error
          else {
            root.pendingKey = data.key
            root.pendingMode = data.mode
            root.resultText = data.key + ' ' + data.mode + ' · ' + Math.round(data.confidence*100) + '%'
          }
        } catch(e) { root.resultText = 'Invalid detector result' }
      }
    }
    onExited: function(code) { if (code && root.resultText === 'Listening offline…') root.resultText = 'Check audio format and decoder' }
  }
  RackPush { text: "Detect key"; enabled: !analyzer.running; onClicked: picker.open() }
  SafeText { text: root.resultText; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.caption; width: Math.min(implicitWidth, parent.width); wrapMode: Text.Wrap }
  RackPush { text: "Confirm"; enabled: !!root.pendingKey; onClicked: root.keyConfirmed(root.pendingKey, root.pendingMode) }
}
