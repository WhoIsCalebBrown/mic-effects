import importlib.machinery
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
cli = importlib.machinery.SourceFileLoader("mic_effects_cli", str(ROOT / "scripts/mic-effects")).load_module()


class Stream:
    def __init__(self, mic=None):
        self.writes = []
        self.mic = mic or {"muted": False, "bypass": False, "settings": {}, "userPresets": []}
        self.reads = [self.reply()]

    def reply(self):
        return (json.dumps({"type": "state", "mic": self.mic}) + "\n").encode()

    def write(self, data):
        self.writes.append(data)
        msg = json.loads(data)
        if msg["cmd"] == "get":
            self.reads.append(self.reply())
        else:
            self.reads.append(b'{"type":"ok"}\n')

    def readline(self):
        return self.reads.pop(0)
    def close(self): pass


class Sock:
    def __init__(self, stream):
        self.stream = stream
        self.stream.reads.insert(0, self.stream.reply())
    def __enter__(self): return self
    def __exit__(self, *args): pass
    def settimeout(self, *args): pass
    def connect(self, *args): pass
    def close(self): pass
    def sendall(self, data): self.stream.write(data)
    def makefile(self, *args, **kwargs): return self.stream


class CliTests(unittest.TestCase):
    def setUp(self):
        self.stream = Stream()
        self.socket_patch = patch.object(cli.socket, "socket", side_effect=lambda *a: Sock(self.stream))
        self.socket_patch.start()
        self.out = patch("sys.stdout", new_callable=io.StringIO); self.stdout = self.out.start()
        self.err = patch("sys.stderr", new_callable=io.StringIO); self.stderr = self.err.start()
    def tearDown(self): self.socket_patch.stop(); self.out.stop(); self.err.stop()
    def run_cli(self, *args): return cli.main(list(args))
    def requests(self): return [json.loads(x) for x in self.stream.writes]

    def test_personal_preset_overrides_factory_and_full_settings_export(self):
        self.stream.mic["userPresets"] = [{"key":"clean", "name":"My Clean", "settings":{"eq":[{"freq":220,"gain":2,"q":1}], "chain":["eq"], "autoTuneNotes":["c","e"]}}]
        self.assertEqual(self.run_cli("preset", "clean"), 0)
        self.assertEqual(self.requests()[-1]["mic"]["settings"]["autoTuneNotes"], ["c", "e"])
        with tempfile.TemporaryDirectory() as d:
            path = str(Path(d) / "out.json")
            self.assertEqual(self.run_cli("export", "clean", path), 0)
            exported = json.loads(Path(path).read_text())
            self.assertEqual(exported["settings"]["eq"], [{"freq":220,"gain":2,"q":1}])
            self.assertEqual(exported["settings"]["chain"], ["eq"])
            self.assertEqual(exported["settings"]["autoTuneNotes"], ["c", "e"])

    def test_bypass_toggles_and_import_never_overwrites(self):
        self.stream.mic["settings"]["enabled"] = False
        self.assertEqual(self.run_cli("bypass"), 0)
        self.assertEqual(self.requests()[-1]["mic"]["settings"]["enabled"], True)
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "preset.json"
            path.write_text(json.dumps({"version":1,"key":"taken","name":"Name","settings":{"eq":[]}}))
            self.stream.mic["userPresets"] = [{"key":"taken","name":"Existing","settings":{}}]
            self.assertNotEqual(self.run_cli("import", str(path)), 0)
            self.assertFalse(any(x["cmd"] == "presetImport" for x in self.requests()))

    def test_input_uses_daemon_source_and_skips_unsolicited_state_before_ack(self):
        self.stream.mic["sources"] = [{"name":"alsa_input.usb-Mic"}]
        self.stream.reads = [self.stream.reply()]
        def write(data):
            self.stream.writes.append(data)
            self.stream.reads += [self.stream.reply(), b'{"type":"ok"}\n']
        self.stream.write = write
        self.assertEqual(self.run_cli("input", "alsa_input.usb-Mic"), 0)
        self.assertEqual(self.requests()[-1], {"cmd":"set", "mic":{"source":"alsa_input.usb-Mic"}})

    def test_band_settings_validation(self):
        cli.validate_settings({"enhanceBands":{"comp":[1,0.8,0.4], "eqOn":[True, False]}})
        for bands in ({"comp":[1,2]}, {"eqOn":[1,0]}, {"eqRange":[1,"bad"]}, {"bad":[]}, []):
            with self.subTest(bands=bands), self.assertRaises(ValueError):
                cli.validate_settings({"enhanceBands":bands})

    def test_invalid_settings_schema_rejected(self):
        for settings in ({"enabled":"false"}, {"source":"mic"}, {"eq":[{"freq":100,"gain":2,"q":1,"bogus":1}]}):
            with self.subTest(settings=settings), self.assertRaises(ValueError): cli.validate_settings(settings)

    def test_validation_covers_nested_settings_and_nonfinite_numbers(self):
        for settings in ({"eq":[{"freq":float("nan")} ]}, {"chain":[{}]}, {"autoTuneNotes":["bad note"]}):
            with self.subTest(settings=settings), self.assertRaises(ValueError): cli.validate_settings(settings)

    def test_privacy_filters_to_mic_effects_source(self):
        outputs = [{"source":4,"properties":{"application.name":"Browser"}},
                   {"source":5,"properties":{"application.name":"Recorder"}}]
        replies = [json.dumps([{"index":4,"name":"mic-effects_output","description":"Microphone Effects"}]), json.dumps(outputs)]
        with patch.object(cli.subprocess, "run", side_effect=lambda *a, **k: type("R", (), {"stdout":replies.pop(0), "returncode":0})()) as run:
            self.assertEqual(cli.privacy_consumers(), [{"application":"Browser","binary":""}])
            self.assertEqual(run.call_args.args[0], ["pactl", "-f", "json", "list", "source-outputs"])

    def test_hold_commands_use_ephemeral_socket_protocol(self):
        self.assertEqual(self.run_cli("ptt", "--seconds", "0.1"), 0)
        self.assertEqual(self.requests()[-1], {"cmd":"holdMute", "muted":False})
        self.stream.writes.clear()
        self.assertEqual(self.run_cli("cough", "--seconds", "0.1"), 0)
        self.assertEqual(self.requests()[-1], {"cmd":"holdMute", "muted":True})

    def test_profile_commands_require_explicit_opt_in(self):
        with tempfile.TemporaryDirectory() as d, patch.object(cli, "profile_path", return_value=Path(d)/"profiles.json"):
            self.assertEqual(self.run_cli("profile", "add", "Editor", "meeting"), 0)
            self.assertNotEqual(self.run_cli("profile", "watch"), 0)
            self.assertEqual(self.run_cli("profile", "enable"), 0)
            with patch.object(cli, "watch_profiles", return_value=0) as watch:
                self.assertEqual(self.run_cli("profile", "watch"), 0)
                watch.assert_called_once()


if __name__ == "__main__": unittest.main()
