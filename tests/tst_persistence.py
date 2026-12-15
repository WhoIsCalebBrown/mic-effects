"""Exercise the daemon protocol with no access to the session's PipeWire socket."""
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time


def exercise(base):
    env = dict(os.environ, HOME=str(base), XDG_RUNTIME_DIR=str(base),
               XDG_CONFIG_HOME=str(base), PIPEWIRE_RUNTIME_DIR=str(base),
               PIPEWIRE_REMOTE='nonexistent-test-graph')
    path = base / 'mic-effects'
    cfg = path / 'config.json'
    proc = subprocess.Popen([sys.argv[1], 'run'], env=env, stderr=subprocess.DEVNULL)
    try:
        with socket.socket(socket.AF_UNIX) as sock:
            sock.settimeout(3)
            for _ in range(80):
                try:
                    sock.connect(str(path / 'ctl.sock'))
                    break
                except (FileNotFoundError, ConnectionRefusedError):
                    assert proc.poll() is None
                    time.sleep(.05)
            stream = sock.makefile('rb')
            initial = json.loads(stream.readline())['mic']['settings']

            def call(cmd, **kw):
                sock.sendall(json.dumps(dict(cmd=cmd, **kw)).encode() + b'\n')
                while True:
                    reply = json.loads(stream.readline())
                    if reply['type'] != 'state' or cmd == 'get':
                        return reply

            # Simulate rename failure, even when running as root in CI.
            cfg.mkdir()
            assert call('presetSave', key='meeting', name='Test')['type'] == 'error'
            cfg.rmdir()
            assert not call('get')['mic']['userPresets']
            assert call('presetImport', key='demo', name='Demo', settings={'studioMode': True})['type'] == 'ok'
            state = call('get')['mic']
            assert state['settings'] == initial
            assert state['userPresets'][0]['settings']['studioMode']
            assert json.loads(cfg.read_text())['userPresets'] == state['userPresets']
            assert cfg.stat().st_mode & 0o077 == 0
            assert call('presetImport', key='bad', name='Bad', settings=[])['type'] == 'error'
            assert call('presetRename', key='demo', name='Demo 2')['type'] == 'ok'
            assert json.loads(Path(str(cfg)+'.bak').read_text())['userPresets'][0]['name'] == 'Demo'
            assert call('midiNotes', notes=['c', 'd#'])['type'] == 'ok'
            assert call('get')['mic']['midiNotes'] == ['c','d#']
            assert call('midiNotes', notes=[])['type'] == 'ok'
            cli = Path(__file__).resolve().parents[1] / 'scripts/mic-effects'
            def run(*args):
                return subprocess.check_output([sys.executable, cli, *args], env=env, timeout=5)
            run('preset', 'studio-smooth')
            assert json.loads(run('status'))['estimatedLatencyMs'] == 60
            run('export','studio-smooth',str(base/'sample.json'))
            run('import',str(base/'sample.json'))
            run('preset','vocoder')
            assert json.loads(run('status'))['settings']['vocoder']
            run('preset','studio-smooth')
            assert not json.loads(run('status'))['settings']['vocoder']
            run('mute'); run('ptt','--seconds','0.05')
            assert json.loads(run('status'))['muted']
            print('Preset import, rollback and backup PASS')
    finally:
        proc.terminate()
        proc.wait(timeout=5)


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as tmp:
        exercise(Path(tmp))
