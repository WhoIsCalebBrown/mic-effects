import QtQuick

// Independent speech enhancement inserts. Compact chips keep the rack short;
// click the percentage to cycle its amount in useful steps.
Item {
  id: control
  property var settings: ({})
  property var changeSetting
  function activate(key, amount, active, rightClick) {
    if (rightClick && active) {
      var value = settings[amount] === undefined ? 0.5 : settings[amount]
      changeSetting(amount, value >= 0.9 ? 0.1 : Math.round((value + 0.2)*10)/10)
    } else changeSetting(key, !active)
  }
  implicitWidth: row.implicitWidth
  implicitHeight: row.implicitHeight
  Flow {
    id: row
    width: control.width > 0 ? control.width : implicitWidth
    spacing: 4
    Repeater {
      model: [
        { key: "enhance", label: "MB/Sat", amount: "enhanceAmount" },
        { key: "enhanceDynamicEq", label: "Dyn EQ", amount: "enhanceDynamicEqAmount" },
        { key: "enhanceDePlosive", label: "Plosive", amount: "enhanceDePlosiveAmount" },
        { key: "enhanceDeClick", label: "De-click", amount: "enhanceDeClickAmount" },
        { key: "enhanceExciter", label: "Exciter", amount: "enhanceExciterAmount" },
        { key: "enhanceRoomTail", label: "Room tail", amount: "enhanceRoomTailAmount" }
      ]
      delegate: Rectangle {
        required property var modelData
        objectName: modelData.key
        property bool active: !!control.settings[modelData.key]
        width: label.implicitWidth + 12; height: 24; radius: 4
        color: active ? "#3d6d78" : "#353941"
        SafeText { id: label; anchors.centerIn: parent; text: modelData.label + (active ? " " + Math.round((control.settings[modelData.amount] === undefined ? 0.5 : control.settings[modelData.amount])*100)+"%" : ""); color: "#e0e3e8"; font.pixelSize: 10 }
        MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: control.activate(modelData.key, modelData.amount, active, mouse.button === Qt.RightButton) }
      }
    }
  }
}
