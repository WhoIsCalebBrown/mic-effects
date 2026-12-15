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
  StudioDynamics metrics;
  assert(metrics.readyForNoise());
  assert(metrics.reductionDb() == 0.f && metrics.noiseReductionDb() == 0.f);
  assert(metrics.speechProbability() >= 0.f && metrics.speechProbability() <= 1.f);
  StudioDeEsser deesser;
  assert(deesser.reductionDb() == 0.f);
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
static void customControlsChangeSound() {
  std::vector<float> a(48000), b(48000);
  for (int i=0;i<48000;++i) a[i]=b[i]=.2f*std::sin(6.2831853f*440*i/48000.f);
  StudioDynamics da, db;
  da.compress(a.data(), (int)a.size(), -24, 4);
  db.compress(b.data(), (int)b.size(), -24, 4, 80, 800, 18, false, 8, true);
  double delta=0; for (size_t i=1000;i<a.size();++i) delta+=std::abs(a[i]-b[i]);
  assert(delta > 1.0);
  std::vector<float> c(48000), d(48000);
  for (int i=0;i<48000;++i) c[i]=d[i]=.1f*std::sin(6.2831853f*7000*i/48000.f);
  StudioDeEsser ec, ed;
  ec.process(c.data(), (int)c.size(), .6f);
  ed.process(d.data(), (int)d.size(), .6f, 7000, 1800, .9f);
  delta=0; for (size_t i=5000;i<c.size();++i) delta+=std::abs(c[i]-d[i]);
  assert(delta > .1);
}
static void bypassAndToggle() {
  MicSettings s;
  s.enabled = false;
  s.highPass = false;
  s.enhance = s.truePeak = true;
  MicProcessor m;
  m.setRate(48000); m.setSettings(s);
  float plain = .1f;
  m.process(&plain, 1);
  assert(plain == .1f);
  s.enhance = s.truePeak = false;
  s.enabled = s.studioMode = s.voiceIsolation = true;
  s.voiceIsolationIntensity = 0;
  m.setSettings(s);
  std::vector<float> tone(9600,.05f);
  m.process(tone.data(), 4800);
  s.autoLevel = true;
  m.setSettings(s);
  m.process(tone.data()+4800, 4800);
  for (int i=4800; i<9600; ++i) assert(tone[i] > .001f);
}
int main() {
  bypassAndToggle();
  dynamics();
  customControlsChangeSound();
  assert(std::abs(tone(440, true)) < .1);
  assert(std::abs(tone(4500, true) + 4.5) < .2);
  assert(std::abs(tone(12000, true)) < .1);
  puts("Studio spectral de-esser: PASS");
}
