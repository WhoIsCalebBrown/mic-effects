import QtQuick 2.15
import QtTest 1.3
import "../plugin/Presets.js" as Presets
import "../plugin/PresetState.js" as PresetState

TestCase {
  name: "PresetState"
  function test_identifies_live_factory_settings_and_modified_state() {
    var p = Presets.mic[1]
    var live = { enabled: true, voiceIsolationIntensity: 0.6, noiseGate: false, tape: false }
    for (var key in p.set) if (key !== "eqPreset") live[key] = p.set[key]
    compare(PresetState.match([{ key: p.key, set: live }], [], live), p.key)
    live.voiceIsolationIntensity = 0.99
    compare(PresetState.match([{ key: p.key, set: Object.assign({}, live, { voiceIsolationIntensity: 0.6 }) }], [], live), "")
  }
  function test_complete_factory_snapshot_detects_inherited_setting_changes() {
    var preset = { key: "factory", set: { noiseGate: false, voiceIsolationIntensity: 0.6, tape: false } }
    var snapshot = { enabled: true, noiseGate: false, voiceIsolationIntensity: 0.6, tape: false }
    compare(PresetState.match([{ key: preset.key, set: snapshot }], [], snapshot), "factory")
    var changed = Object.assign({}, snapshot, { voiceIsolationIntensity: 0.99 })
    compare(PresetState.match([{ key: preset.key, set: snapshot }], [], changed), "")
    snapshot.autoTuneKey = "c"
    snapshot.autoTuneNotes = []
    var retuned = Object.assign({}, snapshot, { autoTuneKey: "g", autoTuneNotes: ["g"] })
    compare(PresetState.match([{ key: preset.key, set: snapshot }], [], retuned), "")
  }
  function test_favourites_sort_first_and_keep_other_order() {
    var items = [{ key: "a" }, { key: "b" }, { key: "c" }]
    var sorted = PresetState.favouritesFirst(items, ["c", "a"])
    compare(sorted.map(function(item) { return item.key }), ["a", "c", "b"])
  }
  function test_user_snapshot_wins_and_live_external_change_is_seen() {
    var users = [{ key: "user-a", name: "Saved", settings: { voiceIsolation: true, enabled: true } }]
    compare(PresetState.match([], users, { voiceIsolation: true, enabled: true }), "user-a")
    compare(PresetState.match([], users, { voiceIsolation: false, enabled: true }), "")
  }
  function test_normalized_float_eq_and_unmentioned_enabled_effects() {
    var live = { enabled: true, voiceIsolation: true, voiceIsolationIntensity: 0.96500003,
      studioMode: true, eq: [{ on: true, type: "bell", freq: 330.00003, gain: -4.00001, q: 0.85 }] }
    var expected = { enabled: true, voiceIsolation: true, voiceIsolationIntensity: 0.965,
      studioMode: true, eq: [{ on: true, type: "bell", freq: 330, gain: -4, q: 0.85 }], tape: false }
    compare(PresetState.matches(expected, live), false) // extra tape setting is missing
    live.tape = true
    compare(PresetState.matches(expected, live), false)
    expected.tape = true
    compare(PresetState.matches(expected, live), true)
    compare(PresetState.match([{ key: "factory-x", set: expected }], [], live), "factory-x")
    compare(PresetState.match([], [{ key: "user-x", settings: expected }], live), "user-x")
  }
  function test_search_and_history_helpers() {
    compare(PresetState.filter([{ key: "a", label: "Studio", description: "Clean voice" }], "clean").length, 1)
    compare(PresetState.pushHistory([], { a: 1 })[0].a, 1)
  }
}
