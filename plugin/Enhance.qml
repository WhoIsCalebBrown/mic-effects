import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: control
  property var settings: ({})
  property var changeSetting
  property bool expanded: false
  function bands() {
    return settings.enhanceBands || {
      comp: [1, 1, 1],
      eqOn: [false, false],
      eqCenter: [1800, 4200],
      eqThreshold: [0.08, 0.06],
      eqRange: [0.25, 0.25]
    };
  }
  function tweakBand(which, field, value) {
    var b = bands(), next = {
      comp: b.comp.slice(),
      eqOn: b.eqOn.slice(),
      eqCenter: b.eqCenter.slice(),
      eqThreshold: b.eqThreshold.slice(),
      eqRange: b.eqRange.slice()
    };
    next[field][which] = value;
    changeSetting("enhanceBands", next);
  }
  property color fg: Commons.Color.foreground
  property color accent: Commons.Color.popups.border
  property string fontFamily: Style.font.family
  property int selected: 0
  readonly property var processors: [
    {key:'enhanceDePlosive', label:'Plosive', help:'Reduce low bursts on P and B sounds.'},
    {key:'enhanceDeClick', label:'De-click', help:'Soften isolated mouth clicks.'},
    {key:'enhanceRoomTail', label:'Room tail', help:'Lower the room sound that trails off after speech.'},
    {key:'enhance', label:'Multiband', help:'Compress low, mid and high bands, then add saturation.'},
    {key:'enhanceDynamicEq', label:'Dyn EQ', help:'Reduce harsh highs. EQ 2 replaces this broad cut when enabled.'},
    {key:'enhanceExciter', label:'Exciter', help:'Add upper harmonics to brighten the voice.'}
  ]
  readonly property var current: processors[selected]
  readonly property var config: bands()
  implicitWidth: Style.space(310)
  implicitHeight: column.implicitHeight
  component Dial: RackKnob { fg: control.fg; fontFamily: control.fontFamily }
  component Key: RackPush { fg: control.fg; accent: control.accent; fontFamily: control.fontFamily }
  component Note: SafeText {
    width: parent.width; wrapMode: Text.Wrap; color: Qt.darker(control.fg, 1.4)
    font.family: control.fontFamily; font.pixelSize: Style.font.caption
  }
  Column {
    id: column; width: parent.width; spacing: Style.space(8)
    Grid {
      width: parent.width; columns: 3; spacing: Style.space(4)
      Repeater {
        model: control.processors
        delegate: Key {
          required property int index
          required property var modelData
          objectName: modelData.key
          width: Math.floor((parent.width - 2*parent.spacing)/3)
          text: modelData.label; hint: modelData.help
          on: index === control.selected
          onClicked: control.selected = index
          Rectangle {
            width: Style.space(4); height: width; radius: width / 2
            x: Style.space(4); anchors.verticalCenter: parent.verticalCenter
            color: control.settings[modelData.key] ? control.accent : 'transparent'
          }
        }
      }
    }
    Note { text: control.current.help }
    Row {
      spacing: Style.space(12)
      Key {
        objectName: 'enhanceEngage'
        anchors.verticalCenter: parent.verticalCenter
        text: 'Engage'; on: !!control.settings[control.current.key]
        onClicked: control.changeSetting(control.current.key, !on)
      }
      Dial {
        property string field: control.current.key + 'Amount'
        objectName: 'enhanceAmountDial'; label: 'Amount'; defaultValue: control.current.key === 'enhanceExciter' ? .35 : control.current.key === 'enhanceRoomTail' ? .4 : .5
        value: control.settings[field] ?? defaultValue
        readout: Math.round(live * 100) + '%'
        onReleased: function(v) { control.changeSetting(field, v) }
      }
      Key { anchors.verticalCenter: parent.verticalCenter; text: control.expanded ? 'Bands ▾' : 'Bands ▸'; on: control.expanded; onClicked: control.expanded = !control.expanded }
    }
    Column {
      visible: control.expanded; width: parent.width; spacing: Style.space(8)
      Note { text: 'MULTIBAND  /  MAX CUT AT FULL AMOUNT' }
      Row {
        spacing: Style.space(8)
        Repeater {
          model: ['Low','Mid','High']
          delegate: Dial {
            required property int index
            required property string modelData
            label: modelData; value: control.config.comp[index]; defaultValue: 1
            inputMax: 12; inputDecimals: 1; readout: (live * 12).toFixed(1) + ' dB'
            onReleased: function(v) { control.tweakBand(index, 'comp', v) }
          }
        }
      }
      Note { text: 'DYNAMIC EQ  /  INDEPENDENT CUTS' }
      Repeater {
        model: 2
        delegate: Row {
          id: bandRow
          required property int index
          spacing: Style.space(6)
          Key {
            anchors.verticalCenter: parent.verticalCenter
            text: 'EQ ' + (bandRow.index + 1); on: control.config.eqOn[bandRow.index]
            onClicked: control.tweakBand(bandRow.index, 'eqOn', !on)
          }
          Dial {
            label: 'Center'; inputMin: 80; inputMax: 20000
            valueToInput: v => 80 * Math.pow(250, v)
            inputToValue: hz => Math.log(hz/80) / Math.log(250)
            value: inputToValue(control.config.eqCenter[bandRow.index])
            readout: Math.round(valueToInput(live)) + ' Hz'
            onReleased: function(v) { control.tweakBand(bandRow.index, 'eqCenter', Math.round(valueToInput(v))) }
          }
          Dial {
            label: 'Thresh'; inputMin: -46; inputMax: -6
            value: Math.max(0, (20*Math.log10(control.config.eqThreshold[bandRow.index])+46)/40)
            readout: Math.round(-46 + live*40) + ' dB'
            onReleased: function(v) { control.tweakBand(bandRow.index, 'eqThreshold', Math.pow(10,(-46+40*v)/20)) }
          }
          Dial {
            label: 'Range'; inputMax: 24; inputDecimals: 1; value: control.config.eqRange[bandRow.index]
            readout: (live * 24).toFixed(1) + ' dB'
            onReleased: function(v) { control.tweakBand(bandRow.index, 'eqRange', v) }
          }
        }
      }
    }
  }
}
