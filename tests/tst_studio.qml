import QtQuick 2.15
import QtTest 1.3
import "../plugin/Presets.js" as Presets

TestCase {
  name: "StudioPresets"
  function test_channels() {
    var studio = Presets.mic.filter(p => p.key === "studio-smooth" || p.key === "night-flight")
    compare(studio.length, 2)
    for (var preset of studio) {
      var s = preset.set
      verify(s.voiceIsolation && s.noiseGate && s.deEsser && s.autoLevel)
      compare(s.chain.slice(0, 5).join(","), "nr,eq,comp,gate,deess")
      compare(s.chain[s.chain.length - 1], "limit")
      compare(Presets.eq.filter(e => e.key === s.eqPreset)[0].bands.length, 6)
    }
    verify(!studio[0].set.autoTune)
    verify(studio[1].set.autoTune && studio[1].set.doubler && studio[1].set.longDelay)
  }
}
