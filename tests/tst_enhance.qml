import QtQuick 2.15
import QtTest 1.3
import "../plugin" as Plugin

TestCase {
  name: "EnhanceControls"
  when: windowShown
  width: 800; height: 100
  property var values: ({})
  Component { id: controlComponent; Plugin.Enhance { settings: values; changeSetting: function(k,v) { var c=Object.assign({},values); c[k]=v; values=c } } }
  function test_independentTogglesAndAmounts() {
    values = ({})
    var item = createTemporaryObject(controlComponent, this)
    verify(item)
    item.width = item.implicitWidth; item.height = item.implicitHeight
    item.activate("enhanceDynamicEq", "enhanceDynamicEqAmount", false, false)
    compare(values.enhanceDynamicEq, true)
    item.activate("enhanceDynamicEq", "enhanceDynamicEqAmount", true, true)
    compare(values.enhanceDynamicEqAmount, 0.7)
    item.activate("enhanceRoomTail", "enhanceRoomTailAmount", false, false)
    compare(values.enhanceRoomTail, true)
  }
}
