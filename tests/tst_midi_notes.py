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
