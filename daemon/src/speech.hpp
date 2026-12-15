#pragma once
#include <algorithm>
#include <cmath>

// Lightweight post-denoise speech dynamics. State is fixed-size and callback-safe.
class SpeechProcessor {
public:
  void reset() { envelope_ = floor_ = 0; transientHold_ = 0; }
  void process(float* x, int n, float probability, bool assist, bool keys, bool adapt) {
    probability = std::clamp(probability, 0.f, 1.f);
    for (int i=0; i<n; ++i) {
      const float a = std::fabs(x[i]);
      envelope_ += (a > envelope_ ? .08f : .002f) * (a-envelope_);
      if (keys && a > envelope_ * 4.f && a > .018f) transientHold_ = 240;
      if (transientHold_ > 0) --transientHold_;
      if (adapt) {
        const float rate = probability < .25f ? .001f : .00001f;
        floor_ += rate * (a-floor_);
      }
      float gain = 1.f;
      if (assist) {
        // Speech probability opens a soft expander around the locally tracked floor.
        const float threshold = std::max(.0015f, floor_ * 2.2f);
        const float level = std::max(a, 1e-8f);
        const float quiet = std::clamp(level / threshold, .08f, 1.f);
        const float speechOpen = .22f + .78f * probability;
        gain = 1.f - (1.f-speechOpen) * (1.f-quiet) * .75f;
      }
      if (keys && transientHold_ > 0 && probability < .65f) gain *= .65f;
      if (adapt && probability < .2f && floor_ > 0.f) {
        const float below = std::clamp(a / std::max(floor_*1.5f, .001f), .15f, 1.f);
        gain *= .75f + .25f*below;
      }
      x[i] *= gain;
    }
  }
private:
  float envelope_ = 0.f, floor_ = 0.f;
  int transientHold_ = 0;
};
