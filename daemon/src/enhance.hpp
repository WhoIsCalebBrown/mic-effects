#pragma once
#include <algorithm>
#include <array>
#include <cmath>

struct EnhanceConfig {
  std::array<float, 3> comp{1.f, 1.f, 1.f};
  std::array<bool, 2> eqOn{false, false};
  std::array<float, 2> eqCenter{1800.f, 4200.f};
  std::array<float, 2> eqThreshold{.08f, .06f};
  std::array<float, 2> eqRange{.25f, .25f};
  bool operator==(const EnhanceConfig& o) const {
    return comp == o.comp && eqOn == o.eqOn && eqCenter == o.eqCenter && eqThreshold == o.eqThreshold &&
           eqRange == o.eqRange;
  }
};

class EnhanceProcessor {
  struct Biquad {
    float b0 = 0, b1 = 0, b2 = 0, a1 = 0, a2 = 0, x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  };

 public:
  void setRate(int r) { rate_ = std::max(8000, r); }
  void reset() {
    low_ = mid_ = prev_ = clickHp_ = clickEnv_ = tailEnv_ = 0.f;
    tailGain_ = 1.f;
    for (auto& e : envelope_) e = 0;
    for (auto& e : eqEnv_) e = 0;
    for (auto& b : eq_) b.x1 = b.x2 = b.y1 = b.y2 = 0;
  }
  void process(float* x, int n, bool on, float amount, bool dynamicEq = false, float eqAmount = 0,
               bool exciter = false, float exciterAmount = 0, bool dePlosive = false, float plosiveAmount = 0,
               bool deClick = false, float clickAmount = 0, bool roomTail = false, float tailAmount = 0,
               const EnhanceConfig& cfg = EnhanceConfig{}) {
    if (!on && !dynamicEq && !exciter && !dePlosive && !deClick && !roomTail && !cfg.eqOn[0] &&
        !cfg.eqOn[1]) {
      reset();
      return;
    }
    const float a = std::clamp(amount, 0.f, 1.f), sr = float(rate_);
    const float c1 = 1.f - std::exp(-2.f * 3.14159265f * 180.f / sr),
                c2 = 1.f - std::exp(-2.f * 3.14159265f * 3200.f / sr);
    const float attack = 1.f - std::exp(-1.f / (.004f * sr)), release = 1.f - std::exp(-1.f / (.12f * sr));
    for (int b = 0; b < 2; b++) {
      float fc = std::clamp(cfg.eqCenter[b], 80.f, sr * .45f), q = 1.2f;
      float w = 2.f * 3.14159265f * fc / sr, alpha = std::sin(w) / (2.f * q), norm = 1.f / (1.f + alpha);
      eq_[b].b0 = alpha * norm;
      eq_[b].b1 = 0;
      eq_[b].b2 = -alpha * norm;
      eq_[b].a1 = -2.f * std::cos(w) * norm;
      eq_[b].a2 = (1.f - alpha) * norm;
    }
    auto compress = [&](float sample, int band, float threshold) {
      float& env = envelope_[band];
      float amp = std::fabs(sample);
      env += (amp > env ? attack : release) * (amp - env);
      float amt = a * std::clamp(cfg.comp[band], 0.f, 1.f);
      return env > threshold ? sample * std::pow(10.f, -12.f * amt * (1.f - threshold / env) / 20.f) : sample;
    };
    for (int i = 0; i < n; i++) {
      const float in = x[i];
      low_ += c1 * (in - low_);
      mid_ += c2 * (in - mid_);
      float lo = low_, md = mid_ - low_, hi = in - mid_;
      float y = on ? compress(lo, 0, .09f) + compress(md, 1, .075f) + compress(hi, 2, .04f) : in;
      for (int b = 0; b < 2; b++)
        if (cfg.eqOn[b]) {
          auto& z = eq_[b];
          float band = z.b0 * y + z.b1 * z.x1 + z.b2 * z.x2 - z.a1 * z.y1 - z.a2 * z.y2;
          z.x2 = z.x1;
          z.x1 = y;
          z.y2 = z.y1;
          z.y1 = band;
          float level = std::fabs(band);
          eqEnv_[b] += (level > eqEnv_[b] ? attack : release) * (level - eqEnv_[b]);
          float threshold = std::clamp(cfg.eqThreshold[b], .005f, .5f),
                range = std::clamp(cfg.eqRange[b], 0.f, 1.f);
          float over = std::clamp((eqEnv_[b] - threshold) / (threshold * 3.f), 0.f, 1.f);
          float cut = 1.f - std::pow(10.f, -24.f * range / 20.f);
          y -= band * cut * over;
        }
      // Keep the original broad high-band dynamic EQ behavior for old settings.
      if (dynamicEq && !cfg.eqOn[1])
        y -= hi * std::clamp(eqAmount, 0.f, 1.f) * .55f * std::min(1.f, std::fabs(hi) * 12.f);
      if (dePlosive) y -= low_ * std::clamp(plosiveAmount, 0.f, 1.f) * std::min(1.f, std::fabs(low_) * 4.f);
      float delta = y - prev_;
      float hp = delta - clickHp_;
      clickHp_ += .035f * (delta - clickHp_);
      float mag = std::fabs(hp);
      clickEnv_ += (mag > clickEnv_ ? .08f : .002f) * (mag - clickEnv_);
      if (deClick && mag > std::max(.16f, clickEnv_ * 3.5f))
        y = prev_ + delta * (1.f - .92f * std::clamp(clickAmount, 0.f, 1.f));
      if (roomTail) {
        float level = std::fabs(y);
        tailEnv_ += (level > tailEnv_ ? .04f : .004f) * (level - tailEnv_);
        float target =
            1.f - std::clamp(tailAmount, 0.f, 1.f) * std::clamp((.045f - tailEnv_) / .045f, 0.f, 1.f);
        tailGain_ += (target < tailGain_ ? .02f : .0008f) * (target - tailGain_);
        y *= tailGain_;
      } else {
        tailEnv_ = std::fabs(y);
        tailGain_ = 1.f;
      }
      if (exciter) {
        float drive = 1.f + std::clamp(exciterAmount, 0.f, 1.f) * 2.f;
        y += (std::tanh(y * drive) - std::tanh(y)) * .22f;
      }
      if (on) {
        float peak = std::fabs(y);
        for (int k = 1; k < 4; k++) peak = std::max(peak, std::fabs(prev_ + (y - prev_) * k * .25f));
        float ceiling = 1.f - .06f * a;
        if (peak > ceiling) y *= ceiling / peak;
      }
      float driven = y * (on ? 1.f + .45f * a : 1.f),
            shaped = on ? std::tanh(driven) / std::tanh(1.f + .45f * a) : driven;
      x[i] = shaped;
      prev_ = y;
    }
  }

 private:
  float envelope_[3]{}, eqEnv_[2]{};
  Biquad eq_[2];
  int rate_ = 48000;
  float low_ = 0, mid_ = 0, prev_ = 0, clickHp_ = 0, clickEnv_ = 0, tailEnv_ = 0, tailGain_ = 0;
};
