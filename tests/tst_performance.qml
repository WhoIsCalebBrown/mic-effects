import QtQuick
import QtTest

TestCase {
  name: "PerformanceMode"
  when: windowShown
  visible: true
  width: 700; height: 500
  function test_performance_component_loads() {
    let c = Qt.createComponent("../plugin/Performance.qml")
    compare(c.status, Component.Ready, c.errorString())
    let p = createTemporaryObject(c, this)
    verify(p)
    verify(findChild(p, "verseSlot") !== null)
    verify(findChild(p, "chorusSlot") !== null)
    verify(findChild(p, "adlibSlot") !== null)
    verify(findChild(p, "adlibHold") !== null)
  }
  function test_slot_restores_snapshot_and_hold_adlib() {
    let c = Qt.createComponent("../plugin/Performance.qml")
    compare(c.status, Component.Ready, c.errorString())
    let calls = []
    let svc = { connected: true, settings: ({ autoLevel: false, space: "none" }), setSettings: function(p) { calls.push(p); return true } }
    let p = createTemporaryObject(c, this, { service: svc, panelOpen: true })
    verify(p)
    verify(p.activate("chorus", p.slotPatches.chorus))
    compare(p.activeSlot, "chorus")
    p.restore()
    compare(p.activeSlot, "")
    compare(calls.length, 2)
    compare(calls[1].autoLevel, false)
    p.activate("adlib", p.slotPatches.adlib)
    p.panelOpen = false
    compare(p.activeSlot, "")
    compare(calls[calls.length - 1].space, "none")
  }
  function test_hold_offline_close() {
    let c = Qt.createComponent('../plugin/Performance.qml')
    let calls = []
    let svc = {connected:true,settings:{megaphone:false},setSettings: function(v){ calls.push(v) }}
    let p = createTemporaryObject(c,this,{service:svc,panelOpen:true})
    p.press(); compare(calls[0].megaphone,true)
    p.service = null; p.panelOpen = false; p.service = svc
    compare(calls.length,2); compare(calls[1].megaphone,false)
    verify(!p.held && !p.restorePending)
  }
  function test_macros_are_configurable() {
    let c = Qt.createComponent("../plugin/Performance.qml")
    let p = createTemporaryObject(c, this, { service: { connected: true, settings: ({}), setSettings: function(patch) { this.last = patch } } })
    verify(findChild(p, "macroEffect") !== null)
    verify(findChild(p, "macroAmount") !== null)
  }
}
