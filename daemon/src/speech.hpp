#pragma once
#include <algorithm>
#include <array>
#include <cmath>

// Stateful post-NR dynamics and a raw-input transient timeline. The detector
// ring is indexed by absolute sample clocks, so callback chunk size is irrelevant.
class SpeechProcessor {
 public:
  void reset() {
    rawEnvelope_ = 0;
    rawHold_ = transientHold_ = speechHold_ = 0;
    rawWrite_ = outputClock_ = 0;
    rawDelay_.fill(0);
    low_ = midLow_ = lowFloor_ = midFloor_ = highFloor_ = 0;
    lowGain_ = midGain_ = highGain_ = 1;
  }
  void setRawDelaySamples(int samples) {
    rawDelaySamples_ = std::clamp(samples, 0, (int)rawDelay_.size() - 1);
  }
  void observeRaw(const float* x, int n, bool enabled, float strength = .5f) {
    strength = std::clamp(strength, 0.f, 1.f);
    for (int i = 0; i < n; ++i, ++rawWrite_) {
      const float a = std::fabs(x[i]);
      rawEnvelope_ += (a > rawEnvelope_ ? .035f : .0008f) * (a - rawEnvelope_);
      if (enabled && strength > 0.f && a >= .0008f &&
          a > std::max(.00035f, rawEnvelope_ * (2.5f - strength)) && a < .08f)
        rawHold_ = static_cast<int>(240 + 240 * strength);
      if (rawHold_ > 0) --rawHold_;
      rawDelay_[rawWrite_ % rawDelay_.size()] = rawHold_ > 0;
    }
  }
  bool keyActivity() const { return rawHold_ > 0; }
  void process(float* x, int n, float probability, bool assist, bool keys, bool adapt,
               float speechStrength = .5f, float keyStrength = .5f, float floorStrength = .5f) {
    probability = std::clamp(probability, 0.f, 1.f);
    speechStrength = std::clamp(speechStrength, 0.f, 1.f);
    keyStrength = std::clamp(keyStrength, 0.f, 1.f);
    floorStrength = std::clamp(floorStrength, 0.f, 1.f);
    if ((!assist || speechStrength == 0.f) && (!keys || keyStrength == 0.f) &&
        (!adapt || floorStrength == 0.f)) {
      outputClock_ += n;
      return;
    }
    for (int i = 0; i < n; ++i, ++outputClock_) {
      if (probability >= .35f)
        speechHold_ = 3840;
      else if (speechHold_ > 0)
        --speechHold_;
      const long long rawAt = (long long)outputClock_ - rawDelaySamples_;
      const bool rawKey = keys && keyStrength > 0.f && rawAt >= 0 &&
                          rawWrite_ - (unsigned long long)rawAt <= rawDelay_.size() &&
                          rawDelay_[(unsigned long long)rawAt % rawDelay_.size()];
      if (rawKey && probability < .68f && speechHold_ == 0)
        transientHold_ = static_cast<int>(120 + 360 * keyStrength);
      if (transientHold_ > 0) --transientHold_;

      // Three fixed one-pole bands (250 Hz and 3 kHz at 48 kHz), each with its
      // own slowly learned stationary floor and independently smoothed gain.
      low_ += .0323f * (x[i] - low_);
      midLow_ += .327f * (x[i] - midLow_);
      const float bands[3] = {low_, midLow_ - low_, x[i] - midLow_};
      float* floors[3] = {&lowFloor_, &midFloor_, &highFloor_};
      float* gains[3] = {&lowGain_, &midGain_, &highGain_};
      const float strengths[3] = {.65f, 1.f, .8f};
      float filtered = 0.f;
      for (int b = 0; b < 3; ++b) {
        const float level = std::fabs(bands[b]);
        if (adapt && floorStrength > 0.f && speechHold_ == 0) {
          const float rate = level > *floors[b] ? .000015f : .000003f;
          *floors[b] += rate * (level - *floors[b]);
        }
        float target = 1.f;
        if (adapt && floorStrength > 0.f && speechHold_ == 0 && *floors[b] > .00002f) {
          const float floor = *floors[b] * (1.35f + 2.0f * floorStrength);
          target = 1.f - (.36f * floorStrength * strengths[b]) * (1.f - std::clamp(level / floor, .08f, 1.f));
        }
        if (keys && transientHold_ > 0 && speechHold_ == 0 && keyStrength > 0.f)
          target *= 1.f - .60f * keyStrength;
        if (assist && speechStrength > 0.f && speechHold_ == 0) {
          const float threshold = std::max(.0015f, (*floors[b]) * (1.7f + floorStrength));
          const float quiet = std::clamp(level / threshold, .08f, 1.f);
          target *= 1.f - (.22f * speechStrength) * (1.f - quiet);
        }
        target = std::clamp(target, 0.f, 1.f);
        *gains[b] += (target < *gains[b] ? .5f : (speechHold_ ? .05f : .0008f)) * (target - *gains[b]);
        filtered += bands[b] * (*gains[b]);
      }
      x[i] = filtered;
    }
  }

 private:
  std::array<unsigned char, 16384> rawDelay_{};
  unsigned long long rawWrite_ = 0, outputClock_ = 0;
  int rawDelaySamples_ = 0, rawHold_ = 0, transientHold_ = 0, speechHold_ = 0;
  float rawEnvelope_ = 0, low_ = 0, midLow_ = 0;
  float lowFloor_ = 0, midFloor_ = 0, highFloor_ = 0, lowGain_ = 1, midGain_ = 1, highGain_ = 1;
};
