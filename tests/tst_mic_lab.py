import importlib.util
import math
import pathlib
import struct
import tempfile
import unittest
import wave

ROOT = pathlib.Path(__file__).resolve().parents[1]
from importlib.machinery import SourceFileLoader
loader = SourceFileLoader('mic_lab', str(ROOT / 'scripts/mic-effects-lab'))
lab = importlib.util.module_from_spec(importlib.util.spec_from_loader('mic_lab', loader))
loader.exec_module(lab)

class LabTests(unittest.TestCase):
    def test_isolate_band(self):
        tone = lambda frequency: [0.1*math.sin(i*2*math.pi*frequency/48000) for i in range(48000)]
        selected = lab.isolate(tone(5000), 5000, 1200)
        other = lab.isolate(tone(440), 5000, 1200)
        self.assertGreater(sum(x*x for x in selected), 100)
        self.assertLess(sum(x*x for x in other), 0.1)

    def test_calibration_combines_real_profiles_and_spectral_sibilance(self):
        rate = 48000
        room = [0.002 * math.sin(i * .31) for i in range(rate)]
        quiet = [0.02 * math.sin(i * .12) for i in range(rate)]
        loud = [0.18 * math.sin(i * .12) for i in range(rate)]
        sib = [0.002 * math.sin(i * .12) + (0.1 * math.sin(i * 2.8) if i > rate//2 else 0) for i in range(rate)]
        result = lab.recommend({'room': room, 'quiet': quiet, 'normal': quiet, 'loud': loud,
                                'keyboard': room, 'sibilance': sib}, rate)
        self.assertLess(result['noiseFloorDb'], -50)
        self.assertGreater(result['compressorRatio'], 1)
        self.assertGreater(result['sibilantFrequency'], 3000)
        self.assertGreater(result['deEsser'], 0)

    def test_capture_command_is_stdout_raw_and_validates_source(self):
        import argparse
        cmd = lab.capture_command('/usr/bin/pw-record', argparse.Namespace(source='alsa_input.test', channel='mono', seconds=10))
        self.assertIn('--raw', cmd)
        self.assertEqual(cmd[cmd.index('--sample-count')+1], '480000')
        self.assertEqual(cmd[-1], '-')
        for source in ('mic-effects', 'alsa_output.monitor'):
            with self.assertRaises(ValueError): lab.validate_source(source)
    def test_mono_capture_uses_left_channel_of_stereo_interface(self):
        raw = [0.25, -0.75, 0.5, -0.5]
        self.assertEqual(list(lab.stereo_to_mono(raw, 'mono')), [0.25, 0.5])
        self.assertEqual(list(lab.stereo_to_mono(raw, 'right')), [-0.75, -0.5])

    def test_playback_explicitly_reads_raw_stdin_without_monitor_target(self):
        cmd = lab.play_command('/usr/bin/pw-play')
        self.assertIn('--raw', cmd)
        self.assertEqual(cmd[-1], '-')
        self.assertNotIn('--target', cmd)

    def test_measurement_recommends_noise_floor_and_gate(self):
        x = [0.001 * math.sin(i * .13) + (0.08 * math.sin(i * .07) if 9000 < i < 26000 else 0) for i in range(48000)]
        result = lab.analyze(x, 48000)
        self.assertLess(result['noiseFloorDb'], -45)
        self.assertGreaterEqual(result['gateThreshold'], 0)
        self.assertIn('eq', result)
        self.assertIn('deEsser', result)

    def test_loudness_match_equalizes_rms_without_unbounded_gain(self):
        matched, gain = lab.loudness_match([0.1] * 100, [0.05] * 100)
        self.assertAlmostEqual(gain, 2.0)
        self.assertAlmostEqual(sum(v*v for v in matched)/len(matched), 0.01, places=6)

    def test_wav_export_is_mono_pcm16(self):
        with tempfile.TemporaryDirectory() as d:
            path = pathlib.Path(d) / 'take.wav'
            lab.write_wav(path, [0.0, 0.5, -0.5], 48000)
            with wave.open(str(path), 'rb') as w:
                self.assertEqual((w.getnchannels(), w.getframerate(), w.getsampwidth(), w.getnframes()), (1, 48000, 2, 3))

if __name__ == '__main__': unittest.main()
