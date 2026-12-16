# Optional microphone effects routing

`scripts/mic-effects-route` explicitly connects named PipeWire ports with
`pw-link`. It never captures audio or changes default devices. Routing requires
`start --yes`; use `pw-link -o` and `pw-link -i` to inspect available ports.

Connect an application's output to an effects processor input, then connect the
effects return to the desired output:

```sh
scripts/mic-effects-route start --yes \
  --dry-in 'Application:output_FL' --dry-out 'Effects:input_FL' \
  --wet-in 'Effects:output_FL' --wet-out 'Output:input_FL'
```

Optionally route music through an independent pair:

```sh
scripts/mic-effects-route start --yes \
  --music-in 'Player:output_FL' --music-out 'Monitor:input_FL'
```

Only complete pairs are accepted. Run `scripts/mic-effects-route stop` to
remove links recorded by this invocation. State is held at
`$MIC_EFFECTS_ROUTE_STATE`, or `$XDG_RUNTIME_DIR/mic-effects-route.links` by
default. If the PipeWire server exits, the links disappear with it; a stale
state file can be removed after confirming those links are gone.

## Offline latency measurement

Record the same distinct marker into two 16-bit PCM WAV files: a reference sent
to the route and the returned recording. Then run:

```sh
scripts/mic-effects-route latency reference.wav returned.wav
```

The command reports the strongest cross-correlation offset in
samples and milliseconds. It reads only the WAV files and does not access
PipeWire. Use a marker with a clear onset and enough silence around it for a
reliable measurement.
