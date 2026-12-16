#include "mic.hpp"
#include "latency.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>
#include <vector>

static unsigned impulseOffset(MicSettings settings) {
  MicProcessor p;
  p.setRate(48000);
  p.setSettings(settings);
  std::vector<float> block(128, 0.f);
  int offset = -1;
  float peak = 0.f;
  for (int base = 0; base < 48000; base += (int)block.size()) {
    std::fill(block.begin(), block.end(), 0.f);
    if (base == 0) block[0] = 0.5f;
    p.process(block.data(), (int)block.size());
    for (int i = 0; i < (int)block.size(); ++i)
      if (std::fabs(block[i]) > peak) { peak = std::fabs(block[i]); offset = base + i; }
  }
  assert(offset >= 0); return unsigned(offset);
}

int main() {
  MicSettings direct;
  direct.highPass = false;
  const int directDelay = impulseOffset(direct);
  assert(directDelay == 0);
  auto guarded = direct; guarded.limiter = guarded.lookaheadLimiter = true;
  assert(impulseOffset(guarded) == 240);
  assert(reportedLatencySamples(guarded,48000) == 240);
  auto natural = direct; natural.autoTune = true; natural.autoTuneAmount = 1; natural.formantPreserve = .7f;
  assert(reportedLatencySamples(natural,48000) == impulseOffset(natural));
  auto spectral = direct;
  spectral.voiceIsolation = true;
  const unsigned spectralDelay = impulseOffset(spectral);
  assert(spectralDelay == 2047); // measured 2048-point OLA onset
  assert(reportedLatencySamples(spectral, 48000) == spectralDelay);
  auto balanced = direct;
  balanced.studioMode = true;
  balanced.voiceIsolation = true;
  balanced.nrAlgorithm = "rnnoise";
  const unsigned studioDelay = impulseOffset(balanced);
  assert(studioDelay == 1440);
  assert(reportedLatencySamples(balanced, 48000) == studioDelay);
  auto studioEss = balanced;
  studioEss.deEsser = true;
  assert(impulseOffset(studioEss) == 2400);
  assert(reportedLatencySamples(studioEss, 48000) == 2400);
  studioEss.noiseGate = true;
  assert(impulseOffset(studioEss) == 2880);
  balanced.studioMode = false;
  assert(reportedLatencySamples(balanced, 48000) == impulseOffset(balanced));
  assert(reportedLatencySamples(studioEss, 48000) == 2880);
  auto classicStudio = balanced;
  classicStudio.nrAlgorithm = "classic";
  assert(reportedLatencySamples(classicStudio, 48000) == 2047);
  auto pitch = direct;
  pitch.pitch = 3.f;
  pitch.formant = 3.f;
  const int pitchDelay = impulseOffset(pitch);
  assert(pitchDelay >= 0);
  auto tuned = direct; tuned.autoTune = true; tuned.autoTuneAmount = 1;
  assert(reportedLatencySamples(tuned,48000) == impulseOffset(tuned));
  assert(std::abs((int)reportedLatencySamples(pitch,48000) - pitchDelay) < 320);
  std::puts("algorithmic latency impulse checks passed");
}
