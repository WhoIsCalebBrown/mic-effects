#pragma once
#include <algorithm>
#include <array>
#include <cmath>

// Causal 4x intersample peak estimate using a short windowed-sinc FIR. This
// bounds detector history to 8 samples (0.17 ms at 48 kHz); it is a safety
// estimate, not a standards-certified true-peak meter.
class InterSampleGuard {
public:
  InterSampleGuard() { design(); }
  void reset() { history_.fill(0); }
  float peak4x(const float* x, int n) {
    float peak = 0;
    for (int i=0; i<n; ++i) {
      shift(x[i]);
      peak = std::max(peak, std::fabs(x[i]));
      for (int p=1; p<4; ++p) {
        float y=0;
        for (int k=0; k<8; ++k) y += coeff_[p][k]*history_[k];
        peak=std::max(peak,std::fabs(y));
      }
    }
    return peak;
  }
  void process(float* x, int n, float ceiling) {
    ceiling=std::clamp(ceiling,.01f,1.f);
    for(int i=0;i<n;++i) {
      shift(x[i]);
      float peak=std::fabs(x[i]);
      for(int p=1;p<4;++p) { float y=0; for(int k=0;k<8;++k)y+=coeff_[p][k]*history_[k]; peak=std::max(peak,std::fabs(y)); }
      const float g=peak>ceiling ? ceiling/peak : 1.f;
      x[i]*=g;
    }
  }
private:
  void shift(float x) { for(int k=7;k>0;--k)history_[k]=history_[k-1]; history_[0]=x; }
  void design() {
    constexpr float pi=3.14159265358979323846f;
    for(int p=1;p<4;++p) {
      float sum=0, frac=1.f-p/4.f;
      for(int k=0;k<8;++k) {
        float t=k-frac;
        float sinc=std::fabs(t)<1e-6f?1.f:std::sin(pi*t)/(pi*t);
        float win=.5f+.5f*std::cos(pi*t/4.f);
        coeff_[p][k]=sinc*win; sum+=coeff_[p][k];
      }
      for(float& c:coeff_[p])c/=sum;
    }
  }
  std::array<float,8> history_{};
  std::array<std::array<float,8>,4> coeff_{};
};

// Local-monitor-only adaptive narrow-band suppressor. A fixed 256-sample
// detector searches 200 Hz–4 kHz; only a persistent bin with concentrated
// energy engages a Q=10 notch, so ordinary broadband speech passes untouched.
class MonitorFeedbackGuard {
public:
  void reset() { fill_=0; persistent_=0; z1_=z2_=0; freq_=0; }
  void process(float* x,int n) {
    for(int i=0;i<n;++i) {
      block_[fill_++]=x[i];
      if(fill_==256) { detect(); fill_=0; }
      const float in=x[i], y=b0_*in+z1_;
      z1_=b1_*in-a1_*y+z2_;
      z2_=b2_*in-a2_*y;
      x[i]=y;
    }
  }
private:
  void detect() {
    constexpr float pi=3.14159265358979323846f;
    float total=1e-9f,best=0; int bestBin=0; float energies[22]{};
    for(int k=1;k<=21;++k) {
      const float step=2*pi*k/256, cs=std::cos(step), sn=std::sin(step);
      float re=0,im=0,oscC=1,oscS=0;
      for(int j=0;j<256;++j) {
        re+=block_[j]*oscC; im-=block_[j]*oscS;
        float next=oscC*cs-oscS*sn; oscS=oscS*cs+oscC*sn; oscC=next;
      }
      float e=re*re+im*im; energies[k]=e; total+=e;
      if(k>=2 && k<=21 && e>best) {best=e;bestBin=k;}
    }
    if(best/total>.30f) {
      if(++persistent_>=3) {
        float l=energies[bestBin-1], c=energies[bestBin], r=energies[bestBin+1];
        float d=std::clamp(.5f*(l-r)/(l-2*c+r),-.5f,.5f);
        tune((bestBin+d)*48000.f/256.f);
      }
    }
    else if(persistent_>0) --persistent_;
    else tune(0);
  }
  void tune(float f) {
    if(f==freq_) return;
    freq_=f;
    if(f==0) { b0_=1;b1_=b2_=a1_=a2_=0;z1_=z2_=0;return; }
    constexpr float pi=3.14159265358979323846f;
    float w=2*pi*f/48000.f, c=std::cos(w), alpha=std::sin(w)/(2*10.f), a0=1+alpha;
    b0_=1/a0;b1_=-2*c/a0;b2_=b0_;a1_=-2*c/a0;a2_=(1-alpha)/a0;
  }
  std::array<float,256> block_{}; int fill_=0,persistent_=0; float freq_=0,z1_=0,z2_=0;
  float b0_=1,b1_=0,b2_=0,a1_=0,a2_=0;
};
