import QtQuick
import QtTest
import '../plugin/Presets.js' as Presets
TestCase {
  name: 'Library'
  visible: true; when: windowShown; width: 520; height: 660
  function test_banks() {
    for (let voice of ['Travis Scott', 'Drake', 'Yeat']) {
      let sounds = Presets.mic.filter(p => p.style === voice)
      compare(sounds.length, 3, voice)
      for (let p of sounds) verify(p.set.autoTune && p.set.limiter && !p.set.autoTuneKey && !!p.description)
    }
    for (let group of ['Studio','Fun']) verify(Presets.mic.filter(p => p.group === group).length >= 2)
    for (let p of Presets.mic) verify(!!p.group, p.key)
  }
  function test_browser() {
    let c = Qt.createComponent('../plugin/Panel.qml')
    compare(c.status, Component.Ready, c.errorString())
    let panel = createTemporaryObject(c, this)
    panel.svc.state = {mic:{settings:panel.micPresetBase(),userPresets:[{key:'personal',name:'Personal',settings:{autoTune:true}}]}}
    panel.opened = true
    let b = findChild(panel, 'presetBrowser')
    verify(!!b, 'Preset bank browser must be in the rack')
    findChild(panel,'browsePresets').clicked()
    tryVerify(() => b.visible)
    let music = findChild(b, 'group-Music')
    wait(80)
    mouseMove(music, 12, 10)
    tryCompare(b, 'current', 'Music')
    compare(panel.presetUndo.length, 0)
    verify(b.results.some(p => p.key === 'orbit-lead'))
    compare(b.results[0].key, "orbit-lead")
    let search = findChild(b, 'bankSearch')
    search.text = 'drake'
    compare(b.results.length, 3)
    search.text = ''
    b.beginEdit(false)
    b.draftName = 'Tour'
    b.toggleMember('orbit-lead')
    b.commit()
    compare(b.current, 'Tour')
    compare(b.results.length, 1)
    b.beginEdit(true)
    b.draftName = 'studio'
    verify(!b.canSave)
    b.draftName = 'Tour 2'
    b.toggleMember('studio-smooth')
    b.commit()
    compare(b.results.length, 2)
    b.browse('My presets')
    compare(b.results[0].key, 'personal')
    b.browse('Tour 2')
    b.beginEdit(true)
    b.removeGroup(); b.removeGroup()
    verify(!b.names.includes('Tour 2'))
    verify(panel.channelPreset('orbit-lead') !== null)
    compare(panel.presetUndo.length, 0)
    b.browse('Music')
    wait(60)
    mouseClick(findChild(b, 'sound-orbit-lead'),10,10)
    compare(panel.presetUndo.length, 1)
    verify(!b.visible)
  }
  function test_keep_name() {
    let c = Qt.createComponent('../plugin/Panel.qml')
    let p = createTemporaryObject(c, this)
    p.svc.state = {mic:{settings:p.micPresetBase(),userPresets:[{key:'personal',name:'My lead',settings:{autoTune:true}}]}}
    p.selectedMicPresetKey = 'personal'
    p.saveSelectedPreset()
    compare(JSON.parse(p.svc.sock.lastWrite).name, 'My lead')
  }
}
