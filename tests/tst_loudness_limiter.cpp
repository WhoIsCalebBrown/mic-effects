#include "mic.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>
#include <vector>

int main() {
  LookaheadLimiter limiter;
  limiter.configure(48000, 0.891f);
  std::vector<float> wave(4096);
  // Fs/4 shifted by 45 degrees has sample peaks of 0.778 but a
  // continuous peak of 1.1. Recover the amplitude by quadrature.
  for (int i = 0; i < (int)wave.size(); ++i) wave[i] = 1.1f * std::sin(1.570796326794897 * (i + .5));
  limiter.process(wave.data(), wave.size());
  for (size_t i = 512; i < wave.size(); ++i) {
    float amplitude = std::hypot(wave[i - 1], wave[i]);
    assert(amplitude <= .893f && amplitude > .85f);
  }
  // Must add real fixed delay and clear it deterministically.
  LookaheadLimiter impulse;
  impulse.configure(48000, .5f);
  float b[32]{};
  b[0] = .2f;
  impulse.process(b, 32);
  assert(std::fabs(b[0]) < 1e-6f);
  impulse.reset();
  LoudnessTarget target;
  target.configure(48000, -18.f);
  std::vector<float> silence(48000, 0.f);
  target.process(silence.data(), silence.size(), true);
  for (float v : silence) assert(std::isfinite(v) && v == 0.f);
  std::vector<float> tone(48000);
  for (size_t i = 0; i < tone.size(); ++i)
    tone[i] = .02f * std::sin(2 * 3.141592653589793 * 220 * i / 48000.);
  target.process(tone.data(), tone.size(), true);
  float loudPeak = 0;
  for (float v : tone) loudPeak = std::max(loudPeak, std::fabs(v));
  assert(loudPeak > .03f && loudPeak < .2f);  // target gain remains bounded
  std::puts("lookahead limiter checks passed");
}
