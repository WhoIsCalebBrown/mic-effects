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
  signal previewRequested(string key)
  signal duplicateRequested(string key)
  signal preference(string field, bool value)
  property bool lockSong: false
  property bool levelMatch: false
  property var recent: []
  readonly property var choice: results[sounds.currentIndex]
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
  readonly property var standard: ['Music','Artist Series','Studio','Fun','Utility','My presets','Favourites','Recent','All']
  readonly property var artists: {
    let list = []
    for (let p of presets) if (p.style && !list.includes(p.style)) list.push(p.style)
    return list.sort().map(n => 'Artist Series / ' + n)
  }
  readonly property var folders: {
    let out = []
    for (let g of custom) {
      let path = g.name.split(' / ')
      for (let i=1; i<=path.length; ++i) {
        let prefix = path.slice(0,i).join(' / ')
        if (!out.includes(prefix)) out.push(prefix)
      }
    }
    return out.sort()
  }
  readonly property var names: standard.concat(folders, artists)
  readonly property var group: custom.find(g => g.name === current)
  readonly property string normalized: draftName.split('/').map(n => n.trim()).join(' / ')
  readonly property bool canSave: normalized.split(' / ').every(n => n.length > 0) &&
    !standard.some(n => n.toLowerCase() === normalized.split(' / ')[0].toLowerCase()) &&
    !custom.some(g => g.name !== original && g.name.toLowerCase() === normalized.toLowerCase())
  function addTo(folder, key) {
    if (!presets.some(p => p.key === key)) return
    store(JSON.stringify(custom.map(g => g.name !== folder || g.keys.includes(key) ? g : {name:g.name, keys:g.keys.concat([key])})))
  }
  readonly property var results: {
    if (search.text.trim()) return State.filter(presets, search.text)
    if (editing || current === 'All') return presets
    if (current === 'Recent') return recent.map(k => presets.find(p => p.key === k)).filter(p => !!p)
    if (current === 'Artist Series') return presets.filter(p => !!p.style)
    if (artists.includes(current)) return presets.filter(p => 'Artist Series / ' + p.style === current)
    if (folders.includes(current)) return presets.filter(p => custom.some(g => (g.name === current || g.name.startsWith(current + ' / ')) && g.keys.includes(p.key)))
    if (current === 'Favourites') return presets.filter(p => p.favourite)
    if (current === 'My presets') return presets.filter(p => p.user)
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
    let entry = {name:normalized, keys:members}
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
      Keys.onDownPressed: sounds.incrementCurrentIndex()
      Keys.onUpPressed: sounds.decrementCurrentIndex()
      onAccepted: if (bank.choice) bank.editing ? bank.toggleMember(bank.choice.key) : bank.selected(bank.choice.key)
    }
    Key { id: done; height: bank.rowHeight; text: bank.editing ? 'Cancel' : 'Close'; onClicked: bank.editing ? bank.cancel() : bank.dismiss() }
  }
  Row {
    visible: bank.editing; width: parent.width; spacing: bank.spacing
    Field {
      id: nameField; objectName: 'groupName'; width: parent.width - save.width - parent.spacing
      placeholderText: 'Group or Parent / Child'; maximumLength: 30; text: bank.draftName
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
        DropArea {
          anchors.fill: parent; keys: ['mic-preset']
          enabled: bank.custom.some(g => g.name === parent.modelData)
          onDropped: function(event) { bank.addTo(parent.modelData,event.source.presetKey); event.acceptProposedAction() }
          Rectangle { anchors.fill: parent; color: 'transparent'; border.color: bank.accent; visible: parent.containsDrag }
        }
        Accessible.name: modelData
        objectName: 'group-' + modelData
        width: groups.width; height: bank.rowHeight; padding: Style.space(5)
        hoverEnabled: true
        highlighted: !search.text.trim() && bank.current === modelData
        // Let the pointer cross neighbouring groups on its way into the sound list.
        Timer {
          interval: 130
          running: !dragLabel.Drag.active && parent.hovered && !bank.editing && !search.text.trim() && bank.current !== parent.modelData
          onTriggered: bank.browse(parent.modelData)
        }
        onClicked: bank.browse(modelData)
        background: Rectangle { color: parent.highlighted || parent.activeFocus ? Qt.rgba(bank.accent.r,bank.accent.g,bank.accent.b,.19) : Qt.rgba(bank.fg.r,bank.fg.g,bank.fg.b,.045) }
        contentItem: LabelText { text: parent.modelData.includes(' / ') ? '  ↳ ' + parent.modelData.split(' / ').pop() : parent.modelData; color: parent.highlighted ? bank.fg : bank.dim; font.capitalization: Font.AllUppercase }
      }
    }
    ListView {
      id: sounds; width: parent.width - (bank.editing ? 0 : groups.width + parent.spacing); height: parent.height
      clip: true; model: bank.results; boundsBehavior: Flickable.StopAtBounds
      onModelChanged: { currentIndex = count ? 0 : -1; if (bank.visible) positionViewAtBeginning() }
      ScrollIndicator.vertical: ScrollIndicator {}
      LabelText {
        anchors.centerIn: parent; width: parent.width - Style.space(10); visible: !sounds.count
        wrapMode: Text.Wrap; elide: Text.ElideNone
        text: search.text.trim() ? 'No matches. Try another name.' : bank.group ? 'Edit this group to add presets.' : bank.current === 'Favourites' ? 'Star a preset to pin it here.' : 'Save a preset to see it here.'
      }
      delegate: Item {
        id: sound
        required property int index
        required property var modelData
        width: sounds.width; height: bank.rowHeight + Style.space(10)
        readonly property bool marked: bank.editing ? bank.members.includes(modelData.key) : bank.activeKey === modelData.key
        ItemDelegate {
          onHoveredChanged: if (hovered) sounds.currentIndex = sound.index
          DragHandler {
            target: null; xAxis.enabled: true; yAxis.enabled: false
            enabled: !bank.editing && bank.custom.length > 0
            onActiveChanged: {
              if (active) { dragLabel.presetKey = sound.modelData.key; dragLabel.Drag.active = true }
              else if (dragLabel.Drag.active) dragLabel.Drag.drop()
            }
            onCentroidChanged: if (active) {
              let pt = parent.mapToItem(bank, centroid.position.x, centroid.position.y)
              dragLabel.x = pt.x; dragLabel.y = pt.y
            }
          }
          objectName: 'sound-' + sound.modelData.key
          width: parent.width - (bank.editing ? 0 : starButton.width); height: parent.height
          hoverEnabled: true; padding: Style.space(4); Accessible.name: sound.modelData.label
          background: Rectangle { color: parent.hovered || parent.activeFocus || sound.index === sounds.currentIndex || sound.marked ? Qt.rgba(bank.accent.r,bank.accent.g,bank.accent.b,.16) : 'transparent' }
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
  Item {
    id: dragLabel; property string presetKey: ''; width: 1; height: 1; z: 3
    visible: Drag.active; Drag.keys: ['mic-preset']; Drag.source: dragLabel
    LabelText { text: dragLabel.presetKey; color: bank.accent }
  }
  Flow {
    visible: !bank.editing && !!bank.choice
    width: parent.width; spacing: bank.spacing
    Key { text: 'Preview'; onClicked: bank.previewRequested(bank.choice.key) }
    Key { text: 'Duplicate'; onClicked: bank.duplicateRequested(bank.choice.key) }
    Key { text: 'Key lock'; on: bank.lockSong; hint: 'Keep current key, scale and notes'; onClicked: bank.preference('lockSong',!on) }
    Key { text: 'Match'; on: bank.levelMatch; hint: 'Use a common speech loudness target'; onClicked: bank.preference('levelMatch',!on) }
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
