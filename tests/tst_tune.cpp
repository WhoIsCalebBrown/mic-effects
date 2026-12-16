#include <cassert>
#include <cmath>
#include "../daemon/src/mic.hpp"

int main() {
    // Professional tune controls default to legacy behavior and can be set independently.
    MicSettings defaults;
    assert(defaults.tuneMode == 0);
    MicSettings changed = defaults;
    changed.autoTune = true;
    changed.tuneMode = 1;
    changed.tuneAttackMs = 12;
    changed.tuneReleaseMs = 90;
    changed.tuneVibrato = 0.25f;
    assert(!(changed == defaults));
    MicProcessor lead;
    lead.setRate(48000);
    changed.tuneMode = 5;
    changed.tuneAttackMs = 1;
    changed.tuneReleaseMs = 1;
    changed.tuneVibrato = .8f;
    lead.setSettings(changed);
    float low = 1000, high = 0;
    for (int block = 0; block < 160; ++block) {
      float x[256];
      for (int i = 0; i < 256; ++i) x[i] = .18f * std::sin(6.283185307 * 220 * (block*256+i)/48000);
      lead.process(x, 256);
      if (block > 40) {
        low = std::min(low,lead.correctedPitchHz());
        high = std::max(high,lead.correctedPitchHz());
      }
    }
    assert(high - low > 6.f && high - low < 25.f);
}
