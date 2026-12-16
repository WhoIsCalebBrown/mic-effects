#pragma once
#include <algorithm>
#include <array>
#include <cmath>

// Fixed storage; one state belongs to the audio engine and is prepared off callback.
struct FxDsp {
  static constexpr int cap = 8192;
  std::array<float, cap> delay{};
  int write = 0;
  float phase[5]{};
  float low[4]{}, env[4]{}, mod[3]{}, carrier[3]{}, saw = 0;
  float process(float x, float* amounts, float rate, float bpm) {
    const float dry = x;
    const float sr = std::max(rate, 8000.f);
    auto read = [&](float d) {
      d = std::clamp(d, 1.f, float(cap - 2));
      float p = write - d;
      while (p < 0) p += cap;
      int i = int(p);
      float f = p - i;
      return delay[i] * (1 - f) + delay[(i + 1) % cap] * f;
    };
    delay[write] = x;
    auto lfo = [&](int i, float hz) {
      phase[i] += 6.28318530718f * hz / sr;
      if (phase[i] > 6.28318530718f) phase[i] -= 6.28318530718f;
      return std::sin(phase[i]);
    };
    // Modulated dual-tap micropitch thickener, tempo-locked chorus/flanger/phaser/rotary.
    for (int i = 0; i < 5; i++)
      if (amounts[i] > 0) {
        float a = amounts[i],
              speed = (i == 0   ? 0.18f
                       : i == 4 ? 4.f
                                : std::clamp(bpm, 40.f, 240.f) / 60.f * (i == 1 ? 0.25f : 0.5f));
        float wave = lfo(i, speed), wet = 0;
        if (i == 0)
          wet = .5f * (read(sr * (.022f + wave * .002f)) + read(sr * (.034f - wave * .002f)));
        else if (i == 1)
          wet = .5f * (read(sr * (.018f + wave * .006f)) + read(sr * (.029f - wave * .007f)));
        else if (i == 2)
          wet = read(sr * (.003f + wave * .0027f));
        else if (i == 3) {
          float z = x;
          for (int k = 0; k < 4; k++) {
            float c = .06f + .42f * (wave + 1) * .5f;
            low[k] += c * (z - low[k]);
            z = 2 * low[k] - z;
          }
          wet = z;
        } else
          wet = x * (.72f + .28f * wave) + read(sr * (.012f + wave * .0015f)) * .28f;
        x += (wet - x) * a * .65f;
      }
    // Bit reduction and saturation/distortion families.
    if (amounts[5] > 0) {
      float a = amounts[5], levels = std::exp2(3 + 11 * (1 - a));
      x = std::round(x * levels) / levels;
    }
    for (int i = 6; i < 12; i++)
      if (amounts[i] > 0) {
        float a = amounts[i], in = x, out = in;
        if (i == 6) out = std::tanh(in * (1 + 8 * a)) / (std::tanh(1 + 8 * a));
        if (i == 7) out = std::clamp(in * (1 + 10 * a), -1.f, 1.f);
        if (i == 8) out = std::sin(in * (1 + 5 * a));
        if (i == 9) out = std::tanh(in * (1 + 12 * a));
        if (i == 10) out = std::clamp(in * (1 + 18 * a), -1.f, 1.f);
        if (i == 11) out = 1.f - std::abs(std::remainder(in * (1 + 12 * a) - 1.f, 4.f));
        x += a * (out - in);
      }
    // Envelope-following four-band formant bank, voiced by the input envelope.
    if (amounts[12] > 0) {
      saw += 110.f / sr;
      saw -= std::floor(saw);
      float form = 0, voice = dry, synth = 2 * saw - 1;
      for (int k = 0; k < 4; k++) {
        float v = voice, c = synth;
        if (k < 3) {
          const float cut[] = {.042f, .15f, .37f};
          mod[k] += cut[k] * (dry - mod[k]);
          carrier[k] += cut[k] * (2 * saw - 1 - carrier[k]);
          v = mod[k] - (k ? mod[k - 1] : 0.f);
          c = carrier[k] - (k ? carrier[k - 1] : 0.f);
          voice = dry - mod[k];
          synth = 2 * saw - 1 - carrier[k];
        }
        env[k] += (std::abs(v) - env[k]) * (std::abs(v) > env[k] ? .015f : .001f);
        form += c * env[k] * (k + 2);
      }
      x += amounts[12] * (form - x);
    } else {
      std::fill_n(env, 4, 0.f);
    }
    write = (write + 1) % cap;
    return std::isfinite(x) ? x : dry;
  }
};
