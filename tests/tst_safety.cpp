#include "../daemon/src/safety.hpp"
#include <cassert>
#include <cmath>
#include <vector>

int main() {
  // A 0.46-cycle tone has sample peaks below full scale but reconstructed
  // peaks above it. The oversampled path should reduce its FIR-estimated peak.
  constexpr int n = 4096;
  std::vector<float> x(n);
  for (int i = 0; i < n; ++i) x[i] = 1.04f * std::sin(2 * 3.14159265f * .46f * i + .35f);
  InterSampleGuard guard;
  const float before = guard.peak4x(x.data(), n);
  guard.reset();
  guard.process(x.data(), n, .89f);
  guard.reset();
  const float after = guard.peak4x(x.data(), n);
  assert(before > .98f);
  assert(after < before && after < .92f);

  MonitorFeedbackGuard monitor;
  std::vector<float> tone(4096, 0.f);
  for (int i = 0; i < (int)tone.size(); ++i) tone[i] = .5f * std::sin(2 * 3.14159265f * 937.5f * i / 48000.f);
  monitor.process(tone.data(), tone.size());
  float energy = 0;
  for (float v : tone) energy += v * v;
  assert(energy < 512.f); // sustained narrow feedback is attenuated
}
