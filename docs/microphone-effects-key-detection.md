# Offline key detection

The pitch stage includes a **Detect key** picker for a local instrumental audio file. The detector reads WAV directly and uses ffmpeg when available for other supported audio formats. It analyzes a short-time spectral chroma profile, presents a key, mode, and relative confidence, then waits for **Confirm** before applying the result to the pitch stage's key and scale.

Python 3 and numpy are required. Install ffmpeg only if you want formats beyond WAV. The helper accepts one local file path and emits JSON; it does not access a microphone or a network service:

```sh
scripts/mic-effects-key /path/to/music.wav
```

Confidence is a relative separation between the top profile matches, not a calibrated probability. Highly percussive, polytonal, or changing-key recordings can produce uncertain estimates.
