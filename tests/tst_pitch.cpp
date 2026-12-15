#include "../daemon/src/mic.hpp"
#include <cmath>
#include <cstdlib>
#include <iostream>

int main() {
  MicSettings defaults;
  if (defaults.autoTuneHumanize != 0.f || defaults.harmony || defaults.harmonyMix != 0.2f) {
    std::cerr << "pitch extensions should default to no additional sound\n";
    return EXIT_FAILURE;
  }
  PitchTracker tracker;
  tracker.init(48000);
  float tone[4800];
  for (int i = 0; i < 4800; ++i) tone[i] = 0.25f * std::sin(2.f * 3.14159265f * 220.f * i / 48000.f);
  tracker.push(tone, 4800);
  if (tracker.period() <= 0 || tracker.confidence() < 0.5f) {
    std::cerr << "220 Hz tone should produce a confident pitch\n";
    return EXIT_FAILURE;
  }
  tracker.reset();
  if (tracker.confidence() != 0.f) {
    std::cerr << "reset should clear pitch confidence\n";
    return EXIT_FAILURE;
  }
  // A deterministic unvoiced signal must not report the previous note as live.
  float noise[4800];
  unsigned state = 17;
  for (float& sample : noise) {
    state = state * 1664525u + 1013904223u;
    sample = ((state >> 8) / 8388608.f - 1.f) * 0.03f;
  }
  tracker.push(noise, 4800);
  if (tracker.period() != 0.f || tracker.confidence() != 0.f) {
    std::cerr << "unvoiced noise should clear pitch feedback\n";
    return EXIT_FAILURE;
  }
  PitchCorrector corrector;
  corrector.init(48000);
  float shifted[4096];
  for (int i = 0; i < 4096; ++i) shifted[i] = 0.2f * std::sin(2.f * 3.14159265f * 220.f * i / 48000.f);
  corrector.process(shifted, 4096, 48000.f / 220.f, std::pow(2.f, 4.f / 12.f));
  float peak = 0;
  for (float sample : shifted) peak = std::max(peak, std::fabs(sample));
  int crossings = 0;
  for (int i = 2048; i < 4096; ++i) if (shifted[i - 1] <= 0.f && shifted[i] > 0.f) ++crossings;
  const float shiftedHz = crossings * 48000.f / 2048.f;
  if (!std::isfinite(peak) || peak < 0.05f || shiftedHz < 245.f || shiftedHz > 305.f) {
    std::cerr << "corrector should produce the requested finite pitch shift\n";
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
