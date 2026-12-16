#include "../daemon/src/mic_fx_dsp.hpp"
#include <cassert>
#include <cmath>
int main() {
  micfx::SpaceDsp dsp;
  double power = 0, re = 0, im = 0;
  for (int i = 0; i < 96000; ++i) {
    const double phase = 6.283185307 * 250 * i / 48000;
    const float y = dsp.process(.2f * std::sin(phase), 48000, 1);
    if (i >= 48000) {
      re += y * std::cos(2 * phase);
      im += y * std::sin(2 * phase);
    }
  }
  assert(std::hypot(re, im) > 100);
  dsp.reset();
  for (int i = 0; i < 48000; ++i) {
    float v = dsp.process(i == 4000 ? 1.f : 0.f, 48000, 0, 1);
    if (i < 4000) assert(v == 0);
    power += v * v;
  }
  assert(power > .001);
}
