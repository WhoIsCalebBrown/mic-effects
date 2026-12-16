import QtQuick
import QtTest
TestCase {
  name: 'Rack'
  when: windowShown
  visible: true
  width: 540; height: 640
  function test_rack() {
    let component = Qt.createComponent('../plugin/Panel.qml')
    compare(component.status, Component.Ready, component.errorString())
    let p = createTemporaryObject(component, this)
    verify(p)
    let settings = p.micPresetBase()
    settings.voiceIsolation = true
    settings.studioMode = true
    settings.keySuppression = true
    p.svc.state = {mic: {settings: settings, rate: 48000}}
    p.opened = true
    compare(p.chain.slice(-2).join(','), 'enhance,limit')
    p.stage = 'enhance'
    verify(findChild(p, 'enhanceEditor') !== null)
    verify(!p.stageOn('enhance'))
    p.svc.state = {mic: {settings: Object.assign({}, settings, {enhanceDeClick:true})}}
    verify(p.stageOn('enhance'))
    p.svc.state = {mic: {settings: settings, rate:48000}}
    for (let key in p.stageLabels) {
      p.stage = key
      wait(30)
    }
    p.stage = 'nr'
    let selector = findChild(p, 'noiseAlgorithm')
    verify(selector !== null, 'NR needs a directly selectable algorithm')
    compare(selector.count, 4)
    verify(selector.width > 0 && selector.height > 0)
    compare(selector.currentText, 'Automatic')
    selector.popup.open()
    tryVerify(function() { return selector.popup.visible && selector.popup.height > 0 })
    compare(selector.popup.contentItem.count, 4)
    selector.popup.close()
    p.advancedView = false
    p.stage = 'pitch'
    verify(findChild(p, 'noiseAlgorithm') !== null)
    settings = Object.assign({}, settings, {nrAlgorithm: 'off'})
    p.svc.state = {mic: {settings: settings, rate: 48000}}
    compare(findChild(p, 'noiseAlgorithm').currentText, 'Off')
    verify(!p.stageOn('nr'))
    for (let mode of ['classic','rnnoise','auto']) {
      for (let fallback of [false,true]) {
        p.svc.state = {mic: {settings: Object.assign({}, settings, {nrAlgorithm: mode}),
                              rate: 48000, processingFallback: fallback}}
        compare(findChild(p, 'speechAssist').enabled, mode !== 'classic' && !fallback)
      }
    }
    compare(settings.speechStrength, 0.5)
    compare(settings.keyStrength, 0.5)
    compare(settings.floorStrength, 0.5)
  }
}
