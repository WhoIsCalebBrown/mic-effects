import QtQuick
import QtQuick.Controls
import qs.Commons
import 'PresetState.js' as State

Column {
  id: bank
  spacing: Style.space(5)
  required property color fg
  required property color accent
  required property color surface
  required property string family
  required property var presets
  required property string saved
  required property string activeKey
  signal store(string data)
  signal selected(string key)
  signal star(string key)
  signal dismiss()
  property string current: 'Studio'
  property bool editing: false
  property string original: ''
  property string draftName: ''
  property var members: []
  property bool confirming: false
  readonly property int rowHeight: Style.spacing.popupRowHeight
  readonly property color dim: Qt.darker(fg, 1.45)
  readonly property var custom: {
    try {
      let list = JSON.parse(saved)
      if (Array.isArray(list)) return list.filter(g => g && typeof g.name === 'string' && Array.isArray(g.keys))
    } catch (e) {}
    return []
  }
  readonly property var names: ['Music','Studio','Fun','Utility','My presets','Favourites','All'].concat(custom.map(g => g.name))
  readonly property var group: custom.find(g => g.name === current)
  readonly property bool canSave: !!draftName.trim() && !names.some(n => n !== original && n.toLowerCase() === draftName.trim().toLowerCase())
  readonly property var results: {
    if (search.text.trim()) return State.filter(presets, search.text)
    if (editing || current === 'All') return presets
    if (current === 'Favourites') return presets.filter(p => p.favourite)
    if (current === 'My presets') return presets.filter(p => p.user)
    if (group) return presets.filter(p => group.keys.includes(p.key))
    return presets.filter(p => p.group === current)
  }
  function browse(name) {
    if (editing) return
    search.clear()
    current = name
  }
  function beginEdit(existing) {
    if (existing && !group) return
    original = existing ? current : ''
    draftName = original
    members = existing ? group.keys.slice() : []
    editing = true
    confirming = false
    search.clear()
    nameField.forceActiveFocus()
    nameField.selectAll()
  }
  function toggleMember(key) {
    members = members.includes(key) ? members.filter(k => k !== key) : members.concat([key])
    confirming = false
  }
  function cancel() {
    editing = false
    confirming = false
    search.clear()
  }
  function commit() {
    if (!editing || !canSave) return
    let entry = {name:draftName.trim(), keys:members}
    let next = original ? custom.map(g => g.name === original ? entry : g) : custom.concat([entry])
    store(JSON.stringify(next))
    cancel()
    current = entry.name
    Qt.callLater(() => groups.positionViewAtIndex(names.indexOf(current), ListView.Contain))
  }
  function removeGroup() {
    if (!editing || !original) return
    if (!confirming) { confirming = true; return }
    store(JSON.stringify(custom.filter(g => g.name !== original)))
    cancel()
    current = 'All'
  }
  onVisibleChanged: {
    if (!visible) cancel()
    else groups.positionViewAtIndex(names.indexOf(current), ListView.Contain)
  }
  Keys.onEscapePressed: { if (editing) cancel(); else dismiss() }
  component Key: RackPush { fg: bank.fg; accent: bank.accent; fontFamily: bank.family }
  component LabelText: SafeText {
    font.family: bank.family; font.pixelSize: Style.font.caption
    elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter; color: bank.dim
  }
  component Field: TextField {
    height: bank.rowHeight; color: bank.fg; placeholderTextColor: bank.dim
    font.family: bank.family; font.pixelSize: Style.font.body; leftPadding: Style.space(6)
    background: Rectangle { color: bank.surface; border.color: parent.activeFocus ? bank.accent : Qt.darker(bank.fg, 3) }
  }
  Row {
    width: parent.width; spacing: bank.spacing
    Field {
      id: search; objectName: 'bankSearch'; width: parent.width - done.width - parent.spacing
      placeholderText: 'Search all presets or artists'
    }
    Key { id: done; height: bank.rowHeight; text: bank.editing ? 'Cancel' : 'Close'; onClicked: bank.editing ? bank.cancel() : bank.dismiss() }
  }
  Row {
    visible: bank.editing; width: parent.width; spacing: bank.spacing
    Field {
      id: nameField; objectName: 'groupName'; width: parent.width - save.width - parent.spacing
      placeholderText: 'Group name'; maximumLength: 30; text: bank.draftName
      onTextEdited: { bank.draftName = text; bank.confirming = false }
      onAccepted: bank.commit()
    }
    Key { id: save; text: 'Save group'; height: bank.rowHeight; enabled: bank.canSave; onClicked: bank.commit() }
  }
  Row {
    width: parent.width; height: Math.max(bank.rowHeight * 7, (bank.rowHeight + Style.space(10)) * 5); spacing: bank.spacing
    ListView {
      id: groups; visible: !bank.editing; width: Math.floor(parent.width * .38); height: parent.height
      clip: true; model: bank.names; boundsBehavior: Flickable.StopAtBounds
      ScrollIndicator.vertical: ScrollIndicator {}
      delegate: ItemDelegate {
        required property string modelData
        Accessible.name: modelData
        objectName: 'group-' + modelData
        width: groups.width; height: bank.rowHeight; padding: Style.space(5)
        hoverEnabled: true
        highlighted: !search.text.trim() && bank.current === modelData
        // Let the pointer cross neighbouring groups on its way into the sound list.
        Timer {
          interval: 130
          running: parent.hovered && !bank.editing && !search.text.trim() && bank.current !== parent.modelData
          onTriggered: bank.browse(parent.modelData)
        }
        onClicked: bank.browse(modelData)
        background: Rectangle { color: parent.highlighted || parent.activeFocus ? Qt.rgba(bank.accent.r,bank.accent.g,bank.accent.b,.19) : Qt.rgba(bank.fg.r,bank.fg.g,bank.fg.b,.045) }
        contentItem: LabelText { text: parent.modelData; color: parent.highlighted ? bank.fg : bank.dim; font.capitalization: Font.AllUppercase }
      }
    }
    ListView {
      id: sounds; width: parent.width - (bank.editing ? 0 : groups.width + parent.spacing); height: parent.height
      clip: true; model: bank.results; boundsBehavior: Flickable.StopAtBounds
      onModelChanged: if (bank.visible) positionViewAtBeginning()
      ScrollIndicator.vertical: ScrollIndicator {}
      LabelText {
        anchors.centerIn: parent; width: parent.width - Style.space(10); visible: !sounds.count
        wrapMode: Text.Wrap; elide: Text.ElideNone
        text: search.text.trim() ? 'No matches. Try another name.' : bank.group ? 'Edit this group to add presets.' : bank.current === 'Favourites' ? 'Star a preset to pin it here.' : 'Save a preset to see it here.'
      }
      delegate: Item {
        id: sound
        required property var modelData
        width: sounds.width; height: bank.rowHeight + Style.space(10)
        readonly property bool marked: bank.editing ? bank.members.includes(modelData.key) : bank.activeKey === modelData.key
        ItemDelegate {
          objectName: 'sound-' + sound.modelData.key
          width: parent.width - (bank.editing ? 0 : starButton.width); height: parent.height
          hoverEnabled: true; padding: Style.space(4); Accessible.name: sound.modelData.label
          background: Rectangle { color: parent.hovered || parent.activeFocus || sound.marked ? Qt.rgba(bank.accent.r,bank.accent.g,bank.accent.b,.16) : 'transparent' }
          contentItem: Column {
            LabelText { width: parent.width; color: sound.marked ? bank.accent : bank.fg; font.pixelSize: Style.font.body; text: (sound.marked ? '✓ ' : '') + sound.modelData.label }
            LabelText { width: parent.width; text: sound.modelData.description }
          }
          ToolTip.visible: hovered; ToolTip.delay: 500; ToolTip.text: sound.modelData.description
          onClicked: bank.editing ? bank.toggleMember(sound.modelData.key) : bank.selected(sound.modelData.key)
        }
        Key {
          id: starButton; visible: !bank.editing; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
          width: bank.rowHeight; text: sound.modelData.favourite ? '★' : '☆'; on: sound.modelData.favourite
          onClicked: bank.star(sound.modelData.key)
        }
      }
    }
  }
  Flow {
    width: parent.width; spacing: bank.spacing
    Key { visible: !bank.editing; text: '+ Group'; onClicked: bank.beginEdit(false) }
    Key { visible: !bank.editing && !!bank.group; text: 'Edit group'; onClicked: bank.beginEdit(true) }
    Key { visible: bank.editing && !!bank.original; hot: true; on: bank.confirming; text: bank.confirming ? 'Confirm delete' : 'Delete group'; onClicked: bank.removeGroup() }
    LabelText {
      height: Style.space(22); width: Math.min(implicitWidth, parent.width)
      text: bank.editing ? (bank.draftName.trim() && !bank.canSave ? 'Name already used' : bank.members.length + ' selected') : bank.results.length + ' presets'
    }
  }
}
