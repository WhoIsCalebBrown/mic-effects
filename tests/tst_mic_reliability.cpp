#include "../daemon/src/mic.hpp"
#include <cassert>
#include <cmath>

int main() {
  MicSettings defaults;

  assert(!defaults.profileCpu);
  MicSettings changed = defaults;
  changed.profileCpu = true;
  assert(changed != defaults);
  MicProcessor processor;
  processor.setSettings(changed);
  float block[128]{};
  processor.process(block, 128);
  const auto stats = processor.diagnostics();
  assert(stats.peakDbfs <= 0.f && stats.peakDbfs >= -120.f);
  assert(stats.discontinuities == 0);
  assert(stats.blockCount == 1 && stats.blockMs > 0);
  float sum=0; for(auto t:stats.stageUs) sum+=t; assert(sum>0);
}
