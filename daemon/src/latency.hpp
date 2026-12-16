#pragma once

#include "mic.hpp"
#include <algorithm>

// Fixed sample delays in the DSP implementations, in series with the orderable
// effect chain. This is algorithmic latency only; PipeWire graph quantum and
// device buffering are reported separately by the graph.
inline unsigned reportedLatencySamples(const MicSettings& s, int rate, bool ready = true) {
  if (!s.enabled || rate <= 0) return 0;
  unsigned n = 0;
  const bool studio = s.studioMode && rate == 48000;
  if (s.voiceIsolation && s.nrAlgorithm != "off") {
    if (rate == 48000 && ready && (s.nrAlgorithm == "rnnoise" || (studio && s.nrAlgorithm == "auto"))) n += 1440u;
    else n += 2047u;
  }
  if (studio && s.deEsser) n += 960u;
  if (studio && s.noiseGate) n += 480u;
  if ((s.autoTune && s.autoTuneAmount > 0.f) || s.pitch != 0.f)
    n += (unsigned)std::max(64, rate * 671 / 48000);
  if ((s.formant + s.tuneThroatLength != s.pitch || (s.formantPreserve > 0 && s.autoTune && s.autoTuneAmount > 0)) && rate == 48000) n += 855u;
  if (s.limiter && s.lookaheadLimiter) n += (unsigned)std::clamp(rate / 200, 24, 1023);
  return n;
}
