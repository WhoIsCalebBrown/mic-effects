#include "mic.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>
#include <vector>

static double tone(float freq, bool active) {
  MicSettings s;
  s.highPass = false;
  s.studioMode = active;
  s.deEsser = true;
  s.deEsserIntensity = 0.5f;
  MicProcessor m;
  m.setRate(48000);
  m.setSettings(s);
  std::vector<float> x(48000);
  for (size_t i = 0; i < x.size(); ++i) x[i] = 0.1f * std::sin(6.283185307 * freq * i / 48000);
  m.process(x.data(), x.size());
  double power = 0;
  for (int i = 24000; i < 48000; ++i) power += x[i] * x[i];
  return 10 * std::log10(power / 120.0);
}

static std::vector<float> render(int block) {
  MicSettings s;
  s.studioMode = s.voiceIsolation = s.noiseGate = s.autoLevel = s.deEsser = true;
  s.noiseGateIntensity = .4f;
  s.voiceIsolationIntensity = .965f;
  MicProcessor m;
  m.setRate(48000);
  m.setSettings(s);
  std::vector<float> data(48000);
  for (int i = 0; i < 48000; ++i) data[i] = .05f * std::sin(.025f*i);
  for (int i = 0; i < 48000; i += block) m.process(data.data()+i, std::min(block, 48000-i));
  s.enabled = false;
  m.setSettings(s);
  float plain = .09f;
  m.process(&plain, 1);
  assert(plain == .09f);
  s.enabled = true;
  m.setSettings(s);
  std::vector<float> silence(8000);
  m.process(silence.data(), silence.size());
  for (float v : silence) assert(std::abs(v) < 1e-6f);
  return data;
}

static void dynamics() {
  MicSettings s;
  s.studioMode = s.noiseGate = true;
  s.noiseGateIntensity = .4f;
  s.highPass = false;
  MicProcessor m;
  m.setRate(48000);
  m.setSettings(s);
  std::vector<float> room(48000, .0001f);
  m.process(room.data(), room.size());
  // Expansion attenuates quiet sounds by 13 dB, not a hard cut to zero.
  assert(std::abs(room.back() - .00002239f) < 1e-7f);
  auto a = render(128), b = render(997);
  assert(a == b);
  float peak = 0;
  for (float v : a) { assert(std::isfinite(v)); peak = std::max(peak, std::abs(v)); }
  assert(peak > .0001f && peak < 1);
}
int main() {
  dynamics();
  assert(std::abs(tone(440, true)) < .1);
  assert(std::abs(tone(4500, true) + 4.5) < .2);
  assert(std::abs(tone(12000, true)) < .1);
  puts("Studio spectral de-esser: PASS");
}
