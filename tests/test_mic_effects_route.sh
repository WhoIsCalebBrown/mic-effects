#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/scripts/mic-effects-route"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
if "$SCRIPT" start --dry-in dummy --dry-out dummy >"$TMP/out" 2>"$TMP/err"; then fail 'accepted missing --yes'; fi
grep -q -- '--yes' "$TMP/err" || fail 'missing opt-in explanation'
if "$SCRIPT" start --yes --dry-in dummy >"$TMP/out" 2>"$TMP/err"; then fail 'accepted incomplete route'; fi
python3 - "$TMP" <<'PY'
import random, struct, sys, wave
from pathlib import Path
root=Path(sys.argv[1]); rate=8000; n=2048; shift=37
ref=[0.0]*n
random.seed(7)
for i in range(100,160): ref[i]=random.uniform(-1,1)
ret=[0.0]*n
for i in range(n-shift): ret[i+shift]=ref[i]
for name, values in [('ref.wav',ref),('return.wav',ret)]:
 with wave.open(str(root/name),'wb') as w:
  w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
  w.writeframes(b''.join(struct.pack('<h',round(v*20000)) for v in values))
PY
"$SCRIPT" latency "$TMP/ref.wav" "$TMP/return.wav" >"$TMP/latency" || fail 'offline latency failed'
grep -Eq '37 samples|4\.625 ms' "$TMP/latency" || { cat "$TMP/latency"; fail 'wrong fixture latency'; }
mkdir -p "$TMP/bin" "$TMP/state"
cat > "$TMP/bin/pw-link" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MOCK_LOG"
MOCK
cat > "$TMP/bin/pw-loopback" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MOCK_LOG"
sleep 20
MOCK
cat > "$TMP/bin/pkill" <<'MOCK'
#!/usr/bin/env bash
printf 'pkill %s\n' "$*" >> "$MOCK_LOG"
MOCK
chmod +x "$TMP/bin/"*
export MOCK_LOG="$TMP/log" PATH="$TMP/bin:$PATH" MIC_EFFECTS_ROUTE_STATE="$TMP/state/routes"
"$SCRIPT" start --yes --dry-in app:out --dry-out fx:in --music-in music:out --music-out sink:in >/dev/null
"$SCRIPT" stop >/dev/null
grep -q 'app:out fx:in' "$TMP/log" || fail 'dry route not connected'
grep -q 'music:out sink:in' "$TMP/log" || fail 'music route not connected'
grep -q -- '-d app:out fx:in' "$TMP/log" || fail 'owned route not disconnected'
