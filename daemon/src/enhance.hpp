#pragma once
#include <algorithm>
#include <cmath>

// Small allocation-free speech enhancer. Two one-pole crossovers isolate low,
// mid and high bands; each receives gentle peak compression before recombine.
// A four-point interpolated tanh stage supplies a conservative peak ceiling.
class EnhanceProcessor {
public:
  void setRate(int r) { rate_ = std::max(8000, r); }
  void reset() { low_ = mid_ = prev_ = 0.f; for (auto& env : envelope_) env = 0.f; }
  void process(float* x, int n, bool on, float amount, bool dynamicEq=false, float eqAmount=0,
               bool exciter=false, float exciterAmount=0, bool dePlosive=false, float plosiveAmount=0,
               bool deClick=false, float clickAmount=0, bool roomTail=false, float tailAmount=0) {
    if (!on && !dynamicEq && !exciter && !dePlosive && !deClick && !roomTail) { reset(); return; }
    const float a = std::clamp(amount, 0.f, 1.f);
    const float c1 = 1.f - std::exp(-2.f * 3.14159265f * 180.f / rate_);
    const float c2 = 1.f - std::exp(-2.f * 3.14159265f * 3200.f / rate_);
    const float attack = 1.f - std::exp(-1.f / (.004f * rate_));
    const float release = 1.f - std::exp(-1.f / (.12f * rate_));
    auto compress = [&](float sample, int band, float threshold) {
      float& env = envelope_[band];
      const float amp = std::fabs(sample);
      env += (amp > env ? attack : release) * (amp-env);
      return env > threshold ? sample * (1.f - a*.55f*(1.f-threshold/env)) : sample;
    };
    for (int i=0;i<n;i++) {
      const float in=x[i]; low_ += c1*(in-low_); mid_ += c2*(in-mid_);
      float lo=low_, md=mid_-low_, hi=in-mid_;
      float y=on ? compress(lo,0,.09f)+compress(md,1,.075f)+compress(hi,2,.04f) : in;
      if (dynamicEq) y -= hi * std::clamp(eqAmount,0.f,1.f) * .55f * std::min(1.f,std::fabs(hi)*12.f);
      if (dePlosive) y -= low_ * std::clamp(plosiveAmount,0.f,1.f) * std::min(1.f,std::fabs(low_)*4.f);
      if (deClick && std::fabs(y-prev_) > .32f) y=prev_+std::copysign(.32f+(std::fabs(y-prev_)-.32f)*(1.f-.85f*std::clamp(clickAmount,0.f,1.f)),y-prev_);
      if (roomTail) { float env=std::fabs(y); if(env<.025f) y*=1.f-std::clamp(tailAmount,0.f,1.f)*(.025f-env)/.025f; }
      if (exciter) { float drive=1.f+std::clamp(exciterAmount,0.f,1.f)*2.f; y += (std::tanh(y*drive)-std::tanh(y))*0.22f; }
      // 4x linear interpolation estimates inter-sample peaks before soft clip.
      if (on) {
        float peak=std::fabs(y); for(int k=1;k<4;k++) peak=std::max(peak,std::fabs(prev_+(y-prev_)*k*.25f));
        const float ceiling=1.f-.06f*a;
        if(peak>ceiling) y*=ceiling/peak;
      }
      const float driven=y*(on ? 1.f+.45f*a : 1.f);
      const float shaped=on ? std::tanh(driven)/std::tanh(1.f+.45f*a) : driven;
      x[i]=shaped; prev_=y;
    }
  }
private:
  float envelope_[3]{};
  int rate_=48000;
  float low_=0, mid_=0, prev_=0;
};
