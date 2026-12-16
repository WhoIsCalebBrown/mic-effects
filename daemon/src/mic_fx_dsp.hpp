#pragma once
#include <algorithm>
#include <cmath>
#include <vector>
namespace micfx {
// A shared circular history. Clearing the valid length on bypass avoids
// zeroing large allocations in the callback or replaying an old take.
class SpaceDsp {
  struct Line {
    std::vector<float> ring = std::vector<float>(300000);
    int pos = 0, valid = 0;
    void push(float v) {
      ring[pos] = v;
      if (++pos == (int)ring.size()) pos = 0;
      valid = std::min(valid + 1, (int)ring.size());
    }
    float tap(int lag) const {
      if (lag > valid || lag < 1) return 0;
      int index = pos - lag;
      return ring[index < 0 ? index + ring.size() : index];
    }
  } tail, echo;
  int clock = 0;
  float lp = 0, envelope = 0;

 public:
  void reset() {
    tail.valid = echo.valid = clock = 0;
    lp = envelope = 0;
  }
  float duck(float input, float rate, float depth) {
    float a = std::abs(input);
    envelope += (a - envelope) / (rate * (a > envelope ? .002f : .14f));
    return 1.f - depth * std::min(.92f, envelope * 8.f);
  }
  float process(float input, float rate, float shimmer = 0, float reverse = 0, float granular = 0,
                float filtered = 0, float seconds = .5f) {
    int beat = std::clamp(int(seconds * rate + .5f), 1, 299999);
    float diffuse = .36f * tail.tap(int(.031f * rate)) + .29f * tail.tap(int(.047f * rate));
    tail.push(input + diffuse);
    // Two overlapping Hann grains, advancing at twice normal speed for
    // shimmer or backwards for reverse ambience. Neither splice cuts hard.
    auto grains = [&](int span, int offset, int slope) {
      int a = clock % span, b = (a + span / 2) % span;
      float w = .5f - .5f * std::cos(6.283185307f * a / span);
      return w * tail.tap(1 + offset + slope * a) + (1 - w) * tail.tap(1 + offset + slope * b);
    };
    float wet = 0;
    int window = int(rate * .04f);
    if (shimmer) wet += shimmer * grains(window, 2 * window, -1);
    if (reverse) wet += reverse * grains(int(.32f * rate), window, 2);
    if (granular) wet += granular * grains(window, beat / 2, 1);
    if (filtered) {
      lp += .22f * (echo.tap(beat) - lp);
      echo.push(input + .48f * lp);
      wet += filtered * lp;
    } else {
      echo.valid = 0;
      lp = 0;
    }
    if (++clock == 1000000000) clock = 0;
    return wet;
  }
};
}  // namespace micfx
