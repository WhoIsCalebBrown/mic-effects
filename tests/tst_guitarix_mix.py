"""End-to-end check in a private PipeWire graph. Run from the repository root:
make -C daemon test-guitarix
Requires WirePlumber 0.5+, pw-cat, and PipeWire's JACK library.
"""
import array
from contextlib import ExitStack
import json
import math
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time
import wave

RATE = 48000
FREQUENCIES = (330, 550, 880, 1320)  # vocal input left/right, Guitarix left/right


def until(description, check, timeout=6):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if check():
            return
        time.sleep(0.08)
    raise AssertionError("Timed out waiting for " + description)


def stop(process):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(2)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()


def test_mix(base, stack):
    env = dict(os.environ, XDG_RUNTIME_DIR=str(base), PIPEWIRE_RUNTIME_DIR=str(base),
               PIPEWIRE_REMOTE="pipewire-0", PIPEWIRE_CONFIG_DIR="/usr/share/pipewire",
               XDG_CONFIG_HOME=str(base/"config"), XDG_STATE_HOME=str(base/"state"),
               XDG_DATA_HOME=str(base/"data"), XDG_CACHE_HOME=str(base/"cache"),
               GIO_USE_VFS="local", JACK_NO_START_SERVER="1")

    def start(*cmd, stdout=subprocess.DEVNULL):
        proc = subprocess.Popen(cmd, env=env, stdin=subprocess.DEVNULL, stdout=stdout)
        stack.callback(stop, proc)
        return proc

    def run(*cmd):
        return subprocess.check_output(cmd, env=env, text=True, timeout=3)

    def control(patch=None):
        with socket.socket(socket.AF_UNIX) as sock:
            sock.settimeout(2)
            sock.connect(str(base/"mic-effects/ctl.sock"))
            with sock.makefile("rwb", buffering=0) as stream:
                state = json.loads(stream.readline())["mic"]
                if patch is None:
                    return state
                stream.write(json.dumps({"cmd": "set", "mic": patch}).encode() + b"\n")
                assert json.loads(stream.readline())["type"] == "ok"

    start("pipewire", "-c", "/usr/share/pipewire/pipewire.conf")
    until("private PipeWire", lambda: (base/"pipewire-0").is_socket())
    # Policy only. The private session must never discover physical hardware.
    start("wireplumber", "-p", "policy")
    until("private session manager", lambda: "WirePlumber" in run("pw-cli", "ls", "Client"))
    run("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
        "node.name=fixture-mic media.class=Audio/Source/Virtual audio.position=[ FL FR ] object.linger=true }")
    start(str(Path(sys.argv[1]).resolve()), "run")
    until("control socket", lambda: (base/"mic-effects/ctl.sock").is_socket())
    control({"source": "fixture-mic", "listen": False, "micChannel": "right",
             "guitarixEnabled": True, "settings": {"highPass": False, "volume": .5}})

    with wave.open(str(base/"voice.wav"), "wb") as wav:
        wav.setparams((2, 2, RATE, 0, "NONE", ""))
        channels = array.array("h", (round(3276 * math.sin(2 * math.pi * f * i/RATE))
                                     for i in range(RATE) for f in FREQUENCIES[:2]))
        if sys.byteorder == "big":
            channels.byteswap()
        for _ in range(60):
            wav.writeframesraw(channels.tobytes())
    start("pw-play", "--target", "0", "-P", "{ node.name=fixture-feed }", str(base/"voice.wav"))
    until("stereo mic feed", lambda: "fixture-feed:output_FR" in run("pw-link", "-o"))
    for channel in ("FL", "FR"):
        run("pw-link", "fixture-feed:output_" + channel, "fixture-mic:input_" + channel)

    output = base/"capture.f32"
    writer = stack.enter_context(output.open("wb"))
    start("pw-record", "--target", "mic-effects", "--raw", "--format", "f32",
          "--rate", str(RATE), "--channels", "1", "-", stdout=writer)
    def start_guitar():
        return start("pw-jack", str(Path(sys.argv[2]).resolve()))

    # Read only freshly recorded samples for each assertion. The four tones
    # occupy exact bins over a tenth of a second, so no FFT package is needed.
    frames = RATE // 10
    basis = [[complex(math.cos(2 * math.pi * f * i / RATE), math.sin(2 * math.pi * f * i / RATE))
              for i in range(frames)] for f in FREQUENCIES]

    def expect(label, expected):
        time.sleep(.45)  # daemon maintenance and graph reconfiguration
        begin = output.stat().st_size
        measured = []
        def matches():
            size = output.stat().st_size
            if size - begin < frames * 4:
                return False
            with output.open("rb") as reader:
                reader.seek(size - frames * 4)
                block = array.array("f")
                block.fromfile(reader, frames)
            measured[:] = [2 * abs(sum(x * y for x, y in zip(block, bin_))) / frames for bin_ in basis]
            return all(abs(a - b) < max(.002, .1 * b) for a, b in zip(measured, expected))
        try:
            until(label, matches, timeout=4)
        except AssertionError as exc:
            raise AssertionError(f"{label}: expected {expected}, measured {measured}") from exc
        print("PASS", label, [round(a, 3) for a in measured], flush=True)

    expect("right vocal input with Guitarix absent", [0, .1, 0, 0])
    guitar = start_guitar()
    expect("right vocal plus both guitar channels", [0, .1, .05, .05])
    run("pw-link", "-d", "gx_head_fx:out_1", "mic-effects-guitar-input:input_FR")
    expect("lost guitar link restored", [0, .1, .05, .05])
    control({"settings": {"volume": 0}})
    expect("vocal trim attenuates only the voice", [0, .1 * 10**(-18/20), .05, .05])
    control({"micChannel": "left", "settings": {"volume": .5}, "guitarixGain": 1})
    expect("left vocal plus guitar at unity", [.1, 0, .1, .1])
    control({"guitarixGain": 0})
    expect("guitar fader at zero", [.1, 0, 0, 0])
    control({"guitarixGain": 1})
    control({"guitarixEnabled": False})
    expect("guitar disabled", [.1, 0, 0, 0])
    control({"guitarixEnabled": True, "guitarixGain": .5, "muted": True})
    expect("master mute", [0, 0, 0, 0])
    control({"muted": False})
    expect("unmute restores both signals", [.1, 0, .05, .05])
    stop(guitar)
    expect("Guitarix exit preserves voice", [.1, 0, 0, 0])
    start_guitar()
    expect("Guitarix restart", [.1, 0, .05, .05])


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="micfx-test-") as tmp, ExitStack() as stack:
        test_mix(Path(tmp), stack)
