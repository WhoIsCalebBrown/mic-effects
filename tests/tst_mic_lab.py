import importlib.util
import math
import pathlib
import struct
import tempfile
import subprocess
import unittest
import wave

ROOT = pathlib.Path(__file__).resolve().parents[1]
from importlib.machinery import SourceFileLoader
loader = SourceFileLoader('mic_lab', str(ROOT / 'scripts/mic-effects-lab'))
lab = importlib.util.module_from_spec(importlib.util.spec_from_loader('mic_lab', loader))
loader.exec_module(lab)

class LabTests(unittest.TestCase):
    def test_analyze_requires_six_usable_recordings(self):
        import json, subprocess, sys
        with tempfile.TemporaryDirectory() as folder:
            def run(action):
                return subprocess.run([sys.executable, lab.__file__, action, folder], capture_output=True, text=True)
            empty = run('recommend')
            self.assertNotEqual(empty.returncode, 0)
            self.assertIn('0/6', empty.stderr)
            self.assertIn('Room noise', empty.stderr)
            self.assertNotIn('Errno', empty.stderr)
            for stem in ('room-noise','quiet-voice','normal-voice','loud-voice','keyboard','sibilance'):
                (pathlib.Path(folder)/(stem+'.raw')).write_bytes(struct.pack('<f', .02) * 144000)
            normal = pathlib.Path(folder)/'normal-voice.raw'
            good = normal.read_bytes()
            normal.write_bytes(b'bad')
            self.assertIn('Normal voice', run('recommend').stderr)
            self.assertEqual(len(json.loads(run('inventory').stdout)['ready']), 5)
            normal.write_bytes(good)
            self.assertIn('compressorRatio', json.loads(run('recommend').stdout))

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

    def test_wav_export_pcm24_and_float32(self):
        with tempfile.TemporaryDirectory() as d:
            for fmt, width, tag in (("pcm24", 3, b"\x00\x00"), ("float32", 4, b"fmt ")):
                path = pathlib.Path(d) / (fmt + '.wav')
                lab.write_wav(path, [-1.0, 0.0, 0.5], 48000, fmt)
                if fmt == 'float32':
                    blob = path.read_bytes()
                    self.assertEqual(struct.unpack_from('<H', blob, 20)[0], 3)
                    self.assertEqual(len(blob), 56)
                else:
                    with wave.open(str(path), 'rb') as w:
                        self.assertEqual(w.getsampwidth(), width)
                        self.assertEqual(w.getnframes(), 3)
            with self.assertRaises(ValueError): lab.write_wav(pathlib.Path(d)/'bad.wav', [0], export_format='pcm8')

    def test_waveform_summary_and_pair_render_use_offline_samples(self):
        samples = [(-1.0 + i / 50) for i in range(100)]
        bins = lab.waveform_bins(samples, 10)
        self.assertEqual(len(bins), 10)
        self.assertAlmostEqual(bins[0][0], -1.0)
        self.assertAlmostEqual(bins[0][1], -0.82)
        with tempfile.TemporaryDirectory() as d:
            dry = pathlib.Path(d) / 'dry.raw'
            wet = pathlib.Path(d) / 'wet.raw'
            lab.write_raw(dry, samples)
            lab.render_take_pair(dry, wet, {}, renderer=lambda x, settings: x)
            with wave.open(str(wet), 'rb') as w:
                self.assertEqual(w.getnframes(), len(samples))
                self.assertEqual(w.getsampwidth(), 3)

    def test_batch_render_names_are_safe_and_non_overwriting(self):
        with tempfile.TemporaryDirectory() as d:
            folder = pathlib.Path(d)
            (folder/'exists.wav').write_bytes(b'keep')
            self.assertEqual(lab.batch_output_path(folder, 'Studio'), folder/'Studio.wav')
            with self.assertRaises(FileExistsError): lab.batch_output_path(folder, 'exists')
            with self.assertRaises(ValueError): lab.batch_output_path(folder, '../escape')
            dry = folder/'dry.raw'; lab.write_raw(dry, [0.1] * 64)
            made = lab.batch_export(dry, folder, {'Preset A': {}}, renderer=lambda x, settings: x)
            self.assertEqual(made, [folder/'Preset A.wav'])

    def test_cli_exposes_waveform_pair_and_batch_commands(self):
        for command in ('waveform', 'pair', 'batch'):
            result = subprocess.run(['python3', str(ROOT / 'scripts/mic-effects-lab'), command, '--help'], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_calibration_validity_reports_silence_and_clipping(self):
        good = [0.05 * math.sin(i * .2) for i in range(144000)]
        self.assertTrue(lab.validate_take(good, 48000)['valid'])
        self.assertIn('quiet', lab.validate_take([0.0] * 144000, 48000)['reason'].lower())
        self.assertIn('clipped', lab.validate_take([1.0] * 144000, 48000)['reason'].lower())

    def test_quiet_room_and_missing_signal(self):
        self.assertTrue(lab.validate_take([.0003]*144000, room=True)['valid'])
        self.assertFalse(lab.validate_take([0.]*144000, room=True)['valid'])

    def test_noise_residual_uses_only_selected_nr(self):
        settings = lab.nr_settings(dict(studioMode=True, voiceIsolation=True, autoTune=True,
                                        keySuppression=True, keyStrength=.7, limiter=True))
        self.assertEqual(settings['nrAlgorithm'], 'rnnoise')
        self.assertEqual(settings['keyStrength'], .7)
        self.assertNotIn('autoTune', settings)
        self.assertNotIn('limiter', settings)
        with self.assertRaises(ValueError):
            lab.nr_settings(dict(voiceIsolation=True, nrAlgorithm='off'))

    def test_noise_residual_subtracts_delay_aligned_nr_only_signal(self):
        dry = [0.1 * math.sin(i * .17) for i in range(512)]
        with self.assertRaises(ValueError):
            lab.noise_residual(dry, dry[:-7])
        residual = lab.noise_residual(dry, dry)
        self.assertEqual(len(residual), len(dry))
        self.assertLess(sum(x*x for x in residual), 1e-8)

if __name__ == '__main__': unittest.main()
