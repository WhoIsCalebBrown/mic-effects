import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: control
  property var settings: ({})
  property var changeSetting
  property color fg: Commons.Color.foreground
  property color accent: Commons.Color.popups.border
  property string fontFamily: Style.font.family
  function value(key) { var v = Number(settings[key]); return isFinite(v) ? Math.max(0, Math.min(1, v)) : 0 }
  component Dial: RackKnob { fg: control.fg; fontFamily: control.fontFamily }
  component Push: RackPush { fg: control.fg; accent: control.accent; fontFamily: control.fontFamily }
  implicitHeight: content.implicitHeight
  Column {
    id: content; width: parent.width
    spacing: Style.space(6)
    SafeText { text: "CREATIVE FX · tempo sync " + Math.round(Math.max(40, Math.min(240, Number(control.settings.tempoBpm) || 120))) + " BPM"; color: control.fg; font.family: control.fontFamily; font.pixelSize: Style.font.caption }
    Flow {
      width: parent.width
      spacing: Style.space(4)
      Repeater {
        model: [
          {key:"fxMicropitch", label:"Thicken"}, {key:"fxChorus", label:"Chorus"}, {key:"fxFlanger", label:"Flanger"},
          {key:"fxPhaser", label:"Phaser"}, {key:"fxRotary", label:"Rotary"}, {key:"fxBitcrush", label:"Crush"},
          {key:"fxTube", label:"Tube"}, {key:"fxTape", label:"Tape"}, {key:"fxTransistor", label:"Trans"},
          {key:"fxSoftClip", label:"Soft clip"}, {key:"fxHardClip", label:"Hard clip"}, {key:"fxWavefold", label:"Fold"}, {key:"fxTalkbox", label:"Talkbox"}
        ]
        delegate: Dial {
          required property var modelData
          label: modelData.label
          value: control.value(modelData.key)
          defaultValue: 0
          readout: Math.round(live * 100) + "%"
          onReleased: function(v) { if (control.changeSetting) control.changeSetting(modelData.key, v) }
        }
      }
    }
  }
}
