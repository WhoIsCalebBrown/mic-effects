import importlib.util
import importlib.machinery
import math
import struct
import subprocess
import tempfile
import unittest
import wave
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "mic-effects-key"
spec = importlib.util.spec_from_loader("mic_effects_key", importlib.machinery.SourceFileLoader("mic_effects_key", str(SCRIPT)))
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


def wav_file(path, frequencies, duration=5.0, rate=22050):
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(rate)
        samples = []
        for n in range(int(duration * rate)):
            value = sum(math.sin(2 * math.pi * hz * n / rate) for hz in frequencies) / len(frequencies)
            samples.append(struct.pack("<h", int(12000 * value)))
        f.writeframes(b"".join(samples))


class KeyDetectTests(unittest.TestCase):
    def test_known_c_major_spectrum(self):
        # C major triad, synthesized as a private test fixture.
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "fixture.wav"
            wav_file(path, [261.63, 329.63, 392.00])
            result = mod.analyze(path)
            self.assertEqual((result["key"], result["mode"]), ("C", "major"))
            self.assertGreater(result["confidence"], 0)

    def test_silence_is_not_a_key(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "silence.wav"
            wav_file(path, [0])
            with self.assertRaises(ValueError):
                mod.analyze(path)

    def test_invalid_input_is_reported(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "bad.wav"
            path.write_text("not audio")
            with self.assertRaises(ValueError):
                mod.analyze(path)


if __name__ == "__main__":
    unittest.main()
