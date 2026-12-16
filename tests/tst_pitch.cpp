#include "../daemon/src/mic.hpp"
#include <cmath>
#include <cstdlib>
#include <iostream>

int main() {
  // A continuous low tone cannot produce a broadband step when the pitch
  // tracker revises its period, even on an octave error mid-splice.
  for (int block : {64, 256, 1024}) {
    PitchCorrector lead;
    lead.init(48000);
    float samples[1024], prev = 0.f, maxStep = 0.f;
    for (int start = 0; start < 24576; start += block) {
      for (int i = 0; i < block; ++i)
        samples[i] = .4f * std::sin(2.f * 3.14159265f * 150.f * (start + i) / 48000.f);
      lead.process(samples, block, (start / 1024) % 2 ? 160.f : 320.f, 1.036f);
      for (int i = 0; i < block; ++i) {
        float v = samples[i];
        if (start >= 2048) maxStep = std::max(maxStep, std::fabs(v - prev));
        prev = v;
      }
    }
    if (maxStep > .014f) {
      std::cerr << "Pitch splice discontinuity: " << maxStep << " at block size " << block << "\n";
      return EXIT_FAILURE;
    }
  }
  MicSettings defaults;
  if (defaults.naturalTune != 0.f || defaults.formantPreserve != 0.f) return EXIT_FAILURE;
  if (defaults.autoTuneHumanize != 0.f || defaults.harmony || defaults.harmonyMix != 0.2f ||
      defaults.harmonyInterval1 != 0.f || defaults.harmonyInterval2 != 7.f ||
      defaults.harmonyMix2 != 0.f) {
    std::cerr << "pitch extensions should default to no additional sound\n";
    return EXIT_FAILURE;
  }
  MicSettings harmony;
  harmony.harmonyInterval1 = 3.f;
  harmony.harmonyInterval2 = 8.f;
  harmony.harmonyMix = .25f;
  harmony.harmonyMix2 = .5f;
  MicSettings copy = harmony;
  if (!(harmony == copy)) return EXIT_FAILURE;
  copy.naturalTune = .4f;
  if (harmony == copy) return EXIT_FAILURE;
  copy = harmony;
  copy.formantPreserve = .6f;
  if (harmony == copy) return EXIT_FAILURE;
  copy = harmony;
  copy.harmonyInterval2 = 9.f;
  if (harmony == copy) return EXIT_FAILURE;
  PitchCorrector voice1, voice2;
  voice1.init(48000); voice2.init(48000);
  float h1[8192], h2[8192];
  for (int i = 0; i < 8192; ++i) h1[i] = h2[i] = 0.2f * std::sin(2.f * 3.14159265f * 220.f * i / 48000.f);
  voice1.process(h1, 8192, 48000.f / 220.f, std::pow(2.f, harmony.harmonyInterval1 / 12.f));
  voice2.process(h2, 8192, 48000.f / 220.f, std::pow(2.f, harmony.harmonyInterval2 / 12.f));
  auto energyNear = [](const float* x, float hz) {
    double re = 0, im = 0;
    for (int i = 4096; i < 8192; ++i) {
      const double a = 2.0 * 3.141592653589793 * hz * i / 48000.0;
      re += x[i] * std::cos(a); im -= x[i] * std::sin(a);
    }
    return re * re + im * im;
  };
  if (energyNear(h1, 220.f * std::pow(2.f, 3.f / 12.f)) < energyNear(h1, 220.f) ||
      energyNear(h2, 220.f * std::pow(2.f, 8.f / 12.f)) < energyNear(h2, 220.f)) {
    std::cerr << "independent harmony intervals should produce their requested pitches\n";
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

  // A checked but silent pair of harmony sends must stay silent in the full
  // processor; it must never fall back to the legacy first-voice level.
  MicSettings noHarmony;
  noHarmony.highPass = false;
  noHarmony.volume = 0.5f;
  MicProcessor plain, silentHarmony;
  plain.setRate(48000); silentHarmony.setRate(48000);
  noHarmony.harmony = false;
  plain.setSettings(noHarmony);
  noHarmony.harmony = true;
  noHarmony.harmonyMix = noHarmony.harmonyMix2 = 0.f;
  silentHarmony.setSettings(noHarmony);
  float a[4096], b[4096];
  for (int i = 0; i < 4096; ++i) a[i] = b[i] = .15f * std::sin(2.f * 3.14159265f * 220.f * i / 48000.f);
  plain.process(a, 4096); silentHarmony.process(b, 4096);
  float difference = 0.f;
  for (int i = 0; i < 4096; ++i) difference = std::max(difference, std::fabs(a[i] - b[i]));
  if (difference > 1e-6f) {
    std::cerr << "zero harmony sends should not activate legacy harmony\n";
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
