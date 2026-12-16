"""Render every shipped patch with the same synthetic voiced input, offline."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

import numpy as np


def main(executable):
    rows = json.loads(Path('scripts/factory-presets.json').read_text())
    t = np.arange(96000) / 48000
    phase = 2 * np.pi * (147*t + 15*t*t + .04*np.sin(29*t))
    source = (.13*np.sin(phase) + .06*np.sin(phase*2) + .04*np.sin(phase*5))
    dry = (source * np.sin(7*t)**2).astype('<f4').tobytes()
    seen = {}
    for row in rows:
        settings = dict(row['set'], autoTuneKey='d#', volume=.5)
        payload = json.dumps(settings).encode() + b'\n' + dry
        wet = subprocess.check_output([executable, 'render'], input=payload, timeout=15)
        peak = np.max(np.abs(np.frombuffer(wet, '<f4')))
        assert len(wet) == len(dry) and .00001 < peak <= 1, (row['key'], peak)
        digest = hashlib.sha256(wet).digest()
        assert digest not in seen, (row['key'], seen.get(digest))
        seen[digest] = row['key']
    print(f'{len(seen)} distinct, bounded factory renders')


if __name__ == '__main__':
    main(sys.argv[1])
