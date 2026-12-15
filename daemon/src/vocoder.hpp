#pragma once
#include "mic.hpp"
#include <algorithm>
#include <cmath>

inline void Vocoder::init(int rate) {
  rate_ = std::max(8000, rate);
  constexpr float low = 180.f, high = 7200.f;
  for (int i = 0; i < Bands; ++i) {
    const float t = (float)i / (Bands - 1);
    const float f = low * std::pow(high / low, t);
    analysis_[i].bandPass((float)rate_, f, 1.15f);
    synthesis_[i].bandPass((float)rate_, f, 1.15f);
  }
  reset();
}
inline void Vocoder::reset() {
  phase_ = 0;
  for (int i = 0; i < Bands; ++i) { analysis_[i].reset(); synthesis_[i].reset(); envelope_[i] = 0; }
}
inline void Vocoder::process(float* x, int n, float mix) {
  mix = std::clamp(mix, 0.f, 1.f);
  if (mix <= 0) return;
  const float release = std::exp(-1.f / (rate_ * .075f));
  const float attack = std::exp(-1.f / (rate_ * .008f));
  const float phaseStep = 110.f / rate_;
  for (int j = 0; j < n; ++j) {
    const float dry = x[j];
    float carrier = 2.f * phase_ - 1.f;
    phase_ += phaseStep;
    if (phase_ >= 1.f) phase_ -= 1.f;
    float wet = 0;
    for (int i = 0; i < Bands; ++i) {
      const float detected = std::abs(analysis_[i].run(dry));
      const float c = detected > envelope_[i] ? attack : release;
      envelope_[i] = c * envelope_[i] + (1.f - c) * detected;
      wet += synthesis_[i].run(carrier) * envelope_[i];
    }
    x[j] = dry + (wet * 2.2f - dry) * mix;
  }
}
