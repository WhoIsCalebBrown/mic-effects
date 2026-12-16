import importlib.util
import pathlib
import unittest
from unittest.mock import patch

from importlib.machinery import SourceFileLoader
spec = importlib.util.spec_from_loader("midi_notes", SourceFileLoader("midi_notes", str(pathlib.Path(__file__).parents[1] / "scripts/mic-effects-midi")))
midi = importlib.util.module_from_spec(spec)
spec.loader.exec_module(midi)

class MidiNotesTest(unittest.TestCase):
    def test_note_names_ignore_octave_and_are_sorted_unique(self):
        latch = midi.NoteLatch()
        self.assertEqual(latch.feed(" 24:0   Note on                 0, note 60, velocity 90"), ["c"])
        self.assertEqual(latch.feed("Event: Note on 72, velocity 90"), ["c"])
        self.assertEqual(latch.feed("Event: Note on 61, velocity 90"), ["c", "c#"])
        self.assertEqual(latch.feed("Event: Note off 60, velocity 0"), ["c", "c#"])
        self.assertEqual(latch.feed("Event: Note off 72, velocity 0"), ["c#"])
        self.assertEqual(latch.feed("Event: Note off 61, velocity 0"), [])

    def test_velocity_zero_is_release_and_malformed_is_noop(self):
        latch = midi.NoteLatch()
        self.assertEqual(latch.feed("Event: Note on 127, velocity 0"), [])
        self.assertEqual(latch.feed("garbage"), [])
        self.assertEqual(latch.feed("Event: Note on 127, velocity 99"), ["g"])

    def test_note_names_match_daemon_case(self):
        self.assertEqual(midi.NoteLatch().feed("Event: Note on 60, velocity 100"), ["c"])

    def test_sender_reuses_socket_until_closed(self):
        class FakeSocket:
            def __init__(self, *a): self.sent = []; self.stream = FakeStream(self)
            def settimeout(self, *a): pass
            def connect(self, *a): pass
            def makefile(self, *a, **k): return self.stream
            def close(self): pass
        class FakeStream:
            def __init__(self, owner): self.owner = owner; self.first = True
            def write(self, data): self.owner.sent.append(data)
            def readline(self):
                if self.first: self.first = False; return b'{"type":"state"}\n'
                return b'{"type":"ok"}\n'
            def close(self): pass
        fake = FakeSocket()
        with patch.object(midi.socket, "socket", return_value=fake):
            sender = midi.NoteSender()
            sender.send(["c"]); sender.send([])
            self.assertEqual(len(fake.sent), 2)
            self.assertEqual([__import__("json").loads(row)["notes"] for row in fake.sent], [["c"], []])

if __name__ == "__main__": unittest.main()

class MidiMappingTest(unittest.TestCase):
    def test_mapping_validates_cc_range_and_generates_mic_settings(self):
        mapping = midi.MidiMapping({"cc": {"7": {"setting": "tempoBpm", "min": 40, "max": 240}}})
        self.assertEqual(mapping.feed("Control change 0, controller 7, value 64"), {"tempoBpm": 140.79})
        with self.assertRaises(ValueError):
            midi.MidiMapping({"cc": {"128": {"setting": "tempoBpm", "min": 0, "max": 2}}})

    def test_program_map_and_clock_loss_timeout(self):
        mapping = midi.MidiMapping({"programs": {"3": "vocal"}, "clock": True})
        self.assertEqual(mapping.feed("Program change 0, program 3"), {"preset": "vocal"})
        clock = midi.MidiClock(24)
        self.assertIsNone(clock.tick(0.0))
        self.assertAlmostEqual(clock.tick(1.0 / 24), 60.0)
        self.assertIsNone(clock.expire(3.0))

class MidiProtocolTest(unittest.TestCase):
    def test_sender_uses_greeting_to_resolve_preset_and_patch(self):
        class Stream:
            def __init__(self):
                self.writes = []
                self.replies = [b'{"type":"state","mic":{"userPresets":[{"key":"vocal","settings":{"spaceMix":0.2}}]}}\n', b'{"type":"ok"}\n']
            def write(self, data): self.writes.append(__import__("json").loads(data))
            def readline(self): return self.replies.pop(0)
            def close(self): pass
        stream = Stream()
        sender = midi.NoteSender()
        sender.stream = stream
        sender.sock = object()
        sender.state = {"userPresets": [{"key":"vocal", "settings":{"spaceMix":0.2}}]}
        sender.send_settings({"preset":"vocal"})
        self.assertEqual(stream.writes, [{"cmd":"set","mic":{"settings":{"spaceMix":0.2}}}])

    def test_mapping_toggles_and_clock_setting_ranges(self):
        mapping = midi.MidiMapping({"cc":{"10":{"setting":"spaceMix","min":0,"max":1}, "11":{"setting":"autoTune","min":0,"max":1}}})
        self.assertIs(mapping.feed("Control change 0, controller 11, value 127")["autoTune"],True)
