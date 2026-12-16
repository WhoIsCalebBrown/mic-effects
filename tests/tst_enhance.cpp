#include "../daemon/src/enhance.hpp"
#include <cassert>
#include <cmath>
#include <vector>
static double diff(const std::vector<float>& a, const std::vector<float>& b) {
  double d = 0;
  for (size_t i = 0; i < a.size(); ++i) d += std::fabs(a[i] - b[i]);
  return d;
}
int main() {
  EnhanceProcessor p;
  p.setRate(48000);
  std::vector<float> x(4800, .2f), original = x;
  p.process(x.data(), (int)x.size(), false, .5f);
  assert(x == original);
  p.reset();
  p.process(x.data(), (int)x.size(), true, 1.f);
  assert(diff(x, original) > 1.0);
  EnhanceConfig cfg;
  cfg.comp = {0.f, 0.f, 1.f};
  auto tone = std::vector<float>(4096);
  for (size_t i = 0; i < tone.size(); ++i) tone[i] = .2f * std::sin(float(i) * .5f);
  cfg.eqOn = {true, false};
  cfg.eqCenter = {800.f, 7000.f};
  cfg.eqThreshold = {.005f, .005f};
  cfg.eqRange = {.95f, .95f};
  auto centered = tone;
  p.reset();
  p.process(centered.data(), centered.size(), false, 0, false, 0, false, 0, false, 0, false, 0, false, 0,
            cfg);
  auto away = std::vector<float>(tone.size());
  for (size_t i = 0; i < away.size(); ++i) away[i] = .2f * std::sin(float(i) * 1.2f);
  auto awayOut = away;
  p.reset();
  p.process(awayOut.data(), awayOut.size(), false, 0, false, 0, false, 0, false, 0, false, 0, false, 0, cfg);
  assert(diff(centered, tone) > diff(awayOut, away) * 2.0);  // resonant EQ peaks near its tuned center
  cfg.comp = {1.f, 0.f, 0.f};
  auto low = tone;
  p.reset();
  p.process(low.data(), low.size(), true, .8f, false, 0, false, 0, false, 0, false, 0, false, 0, cfg);
  assert(diff(low, tone) > 0.1);
  p.reset();
  std::vector<float> peak(128, 2.f);
  p.process(peak.data(), (int)peak.size(), true, 1.f);
  for (float v : peak) assert(std::isfinite(v) && std::fabs(v) <= 1.f);
  auto signal = std::vector<float>(4096);
  for (size_t i = 0; i < signal.size(); ++i) signal[i] = .18f * std::sin(float(i) * .08f);
  auto changed = signal;
  p.reset();
  p.process(changed.data(), changed.size(), false, 0.f, true, .7f, false, 0.f, false, 0.f, false, 0.f, false,
            0.f);
  assert(diff(changed, signal) > 0.01);  // selectable dynamic EQ
  changed = signal;
  p.reset();
  p.process(changed.data(), changed.size(), false, 0.f, false, 0.f, true, .7f, false, 0.f, false, 0.f, false,
            0.f);
  assert(diff(changed, signal) > 0.01);  // exciter
  changed = signal;
  p.reset();
  p.process(changed.data(), changed.size(), false, 0.f, false, 0.f, false, 0.f, true, .7f, false, 0.f, false,
            0.f);
  assert(diff(changed, signal) > 0.01);  // room tail attenuation
  changed = signal;
  changed[1800] = 1.f;
  p.reset();
  p.process(changed.data(), changed.size(), false, 0.f, false, 0.f, false, 0.f, false, 0.f, true, .8f, false,
            0.f);
  assert(std::fabs(changed[1800]) < 1.f);  // de-click transient control
  changed = std::vector<float>(4096, .004f);
  p.reset();
  p.process(changed.data(), changed.size(), false, 0.f, false, 0.f, false, 0.f, false, 0.f, false, 0.f, true,
            1.f);
  assert(std::fabs(changed.back()) < .004f);  // room tail is attenuated
  // Tail reduction follows a decay envelope: onset remains, later decay falls.
  std::vector<float> decay(12000);
  for (size_t i = 0; i < decay.size(); ++i) decay[i] = .4f * std::exp(-float(i) / 2400.f);
  auto reduced = decay;
  p.reset();
  p.process(reduced.data(), reduced.size(), false, 0, false, 0, false, 0, false, 0, false, 0, true, 1.f);
  assert(std::fabs(reduced[0] - decay[0]) < .01f);
  assert(std::fabs(reduced[9000]) < std::fabs(decay[9000]) * .75f);
  // A sharp isolated impulse is attenuated while a smooth steady tone is preserved.
  std::vector<float> click(2048);
  click[900] = .8f;
  auto cleaned = click;
  p.reset();
  p.process(cleaned.data(), cleaned.size(), false, 0, false, 0, false, 0, false, 0, true, 1.f);
  assert(std::fabs(cleaned[900]) < .3f);
  std::vector<float> steady(2048);
  for (size_t i = 0; i < steady.size(); ++i) steady[i] = .2f * std::sin(float(i) * .08f);
  auto steadyOut = steady;
  p.reset();
  p.process(steadyOut.data(), steadyOut.size(), false, 0, false, 0, false, 0, false, 0, true, 1.f);
  assert(diff(steadyOut, steady) < diff(cleaned, click));
}
