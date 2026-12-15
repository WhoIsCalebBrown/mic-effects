#include "../daemon/src/metrics.hpp"
#include <cassert>
#include <cmath>
int main() {
  MicMetrics m;
  float quiet[] = {0.25f, -0.25f};
  m.input(quiet, 2, 48000);
  m.output(quiet, 2);
  assert(!m.clipping());
  assert(m.momentaryDbfs() > -35.f && m.momentaryDbfs() < -8.f);
  float hot[] = {1.1f, 0.f};
  m.input(hot, 2, 48000);
  m.output(hot, 2);
  assert(m.clipping());
  m.clearClip();
  assert(!m.clipping());
  std::array<float, 256> tone{};
  for (int i = 0; i < 256; ++i) tone[i] = std::sin(2.f * 3.14159265f * 8.f * i / 256.f);
  m.input(tone.data(), tone.size(), 48000);
  assert(m.spectrum()[2] > m.spectrum()[0]);
  assert(m.momentaryLufs() > -20.f && m.momentaryLufs() < 0.f);
  m.reduction(4.f, 7.f, .75f, 2.f);
  assert(m.compressorReductionDb() == 4.f && m.noiseReductionDb() == 7.f);
  assert(m.speechProbability() == .75f && m.deEsserReductionDb() == 2.f);
}
