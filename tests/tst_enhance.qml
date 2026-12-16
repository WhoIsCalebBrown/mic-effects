import QtQuick 2.15
import QtTest 1.3
import "../plugin" as Plugin

TestCase {
  name: "EnhanceControls"
  when: windowShown
  visible: true
  width: 800; height: 100
  property var values: ({})
  Component { id: controlComponent; Plugin.Enhance { settings: values; changeSetting: function(k,v) { var c=Object.assign({},values); c[k]=v; values=c } } }
  function test_independentTogglesAndAmounts() {
    values = ({})
    var item = createTemporaryObject(controlComponent, this)
    verify(item)
    item.width = item.implicitWidth; item.height = item.implicitHeight
    let initialHeight = item.implicitHeight
    item.expanded = true
    tryVerify(function() { return item.implicitHeight > initialHeight })
    item.tweakBand(1, "eqOn", true)
    item.tweakBand(1, "eqCenter", 3000)
    compare(values.enhanceBands.eqOn[1], true)
    compare(values.enhanceBands.eqCenter[1], 3000)
    compare(values.enhanceBands.eqCenter[0], 1800)
    findChild(item, 'enhanceDynamicEq').clicked()
    verify(!values.enhanceDynamicEq)
    findChild(item, 'enhanceEngage').clicked()
    compare(values.enhanceDynamicEq, true)
    findChild(item, 'enhanceAmountDial').released(.7)
    compare(values.enhanceDynamicEqAmount, .7)
    findChild(item, 'enhanceRoomTail').clicked()
    findChild(item, 'enhanceEngage').clicked()
    compare(values.enhanceRoomTail, true)
  }
}
