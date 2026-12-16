#include "../daemon/src/mic.hpp"
#include <cmath>
#include <cassert>
int main() {
  MicProcessor a, b;
  a.setRate(48000);
  b.setRate(48000);
  MicSettings s;
  s.harmony = true;
  s.harmonyMix = 0;
  a.setSettings(s);
  s.harmonyInterval4 = -12;
  s.harmonyMix4 = .5;
  s.harmonyDelay4 = 35;
  b.setSettings(s);
  float diff = 0;
  for (int j = 0; j < 100; j++) {
    float x[256], y[256];
    for (int i = 0; i < 256; i++) x[i] = y[i] = .2f * std::sin(6.283185307 * 220 * (j * 256 + i) / 48000);
    a.process(x, 256);
    b.process(y, 256);
    for (int i = 0; i < 256; i++) diff += std::fabs(x[i] - y[i]);
    if (j < 6) assert(diff == 0);
  }
  assert(diff > 10);
}
