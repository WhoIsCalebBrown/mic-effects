#include "../daemon/src/fx_dsp.hpp"
#include <cassert>
#include <cmath>

int main() {
  FxDsp a, b;
  float amounts[13]{};
  amounts[1] = 0.8f;
  float difference = 0.f;
  for (int i = 0; i < 12000; ++i) {
    float input = std::sin(i * 0.071f);
    difference +=
        std::abs(a.process(input, amounts, 48000.f, 90.f) - b.process(input, amounts, 48000.f, 150.f));
  }
  assert(difference > 1.f);
  FxDsp dry;
  float off[13]{};
  for (int i = 0; i < 100; ++i) assert(std::abs(dry.process(.25f, off, 48000.f, 120.f) - .25f) < 1e-6f);
}
