import QtQuick
import QtTest
import "../plugin/NoiseReduction.js" as NR

TestCase {
  name: "MicrophonePanel"
  function test_noiseReductionLabelsAndTelemetry() {
    compare(NR.algorithmLabel("auto"), "Automatic")
    compare(NR.algorithmLabel("classic"), "Classic")
    compare(NR.algorithmLabel("rnnoise"), "RNNoise")
    compare(NR.algorithmLabel("off"), "Off")
    compare(NR.algorithmLabel("unexpected"), "Automatic")
    compare(NR.suppressionPercent(0), 0)
    compare(NR.suppressionPercent(12.5), 12.5)
    compare(NR.suppressionPercent(120), 100)
    compare(NR.suppressionPercent(-3), 0)
  }
}
