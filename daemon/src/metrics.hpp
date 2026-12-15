#pragma once
#include <algorithm>
#include <array>
#include <atomic>
#include <cmath>

// Fixed-size callback analysis. FFT and loudness history are owned by the
// capture thread; readers only see atomic snapshots.
class MicMetrics {
public:
  static constexpr int kSpectrumBins = 32;
  void input(const float* in, int n, int rate) {
    if (rate != rate_) configure(rate);
    for (int i=0; i<n; ++i) {
      const float x = in[i];
      if (std::fabs(x)>1.f) clipping_.store(true, std::memory_order_relaxed);
      const float weighted = kWeight(x);
      const float e=weighted*weighted;
      sum_ += e-energy_[pos_]; energy_[pos_]=e;
      if (++pos_ == (size_t)window_) pos_=0;
      if (count_ < (size_t)window_) ++count_;
      fftInput_[fftPos_++] = x;
      if (fftPos_ == 256) { analyze(fftInput_, inputSpectrum_); for(int b=0;b<kSpectrumBins;++b) inSpec_[b].store(inputSpectrum_[b],std::memory_order_relaxed); fftPos_=0; }
    }
    const float mean=count_ ? sum_/count_ : 0.f;
    lufs_.store(mean>1e-12f ? 10.f*std::log10(mean)-0.691f : -120.f, std::memory_order_relaxed);
  }
  void output(const float* out, int n) {
    for (int i=0;i<n;++i) {
      if (std::fabs(out[i])>1.f) clipping_.store(true, std::memory_order_relaxed);
      fftOutput_[fftOutPos_++] = out[i];
      if (fftOutPos_ == 256) { analyze(fftOutput_, outputSpectrum_); for(int b=0;b<kSpectrumBins;++b) outSpec_[b].store(outputSpectrum_[b],std::memory_order_relaxed); fftOutPos_=0; }
    }
  }
  float momentaryDbfs() const { return lufs_.load(std::memory_order_relaxed); }
  float momentaryLufs() const { return momentaryDbfs(); }
  bool clipping() const { return clipping_.load(std::memory_order_relaxed); }
  void clearClip() { clipping_.store(false, std::memory_order_relaxed); }
  std::array<float,kSpectrumBins> spectrum() const { std::array<float,kSpectrumBins> r{}; for(int i=0;i<kSpectrumBins;++i)r[i]=inSpec_[i].load(std::memory_order_relaxed); return r; }
  std::array<float,kSpectrumBins> outputSpectrum() const { std::array<float,kSpectrumBins> r{}; for(int i=0;i<kSpectrumBins;++i)r[i]=outSpec_[i].load(std::memory_order_relaxed); return r; }
  void reduction(float comp, float nr, float speech, float deess) {
    comp_.store(std::max(0.f,comp),std::memory_order_relaxed); nr_.store(std::max(0.f,nr),std::memory_order_relaxed);
    speech_.store(std::clamp(speech,0.f,1.f),std::memory_order_relaxed); deess_.store(std::max(0.f,deess),std::memory_order_relaxed);
  }
  float compressorReductionDb() const { return comp_.load(std::memory_order_relaxed); }
  float noiseReductionDb() const { return nr_.load(std::memory_order_relaxed); }
  float speechProbability() const { return speech_.load(std::memory_order_relaxed); }
  float deEsserReductionDb() const { return deess_.load(std::memory_order_relaxed); }
private:
  using Frame = std::array<float,256>;
  void configure(int rate) { rate_=std::max(rate,1); window_=std::clamp(rate_*2/5,1,(int)energy_.size()); energy_.fill(0); pos_=count_=0; sum_=0; fftPos_=fftOutPos_=0; hpX1_=hpX2_=hpY1_=hpY2_=shelfX1_=shelfX2_=shelfY1_=shelfY2_=0; }
  float kWeight(float x) {
    // BS.1770 K-weighting biquads at the engine's 48 kHz rate.
    float sh=1.53512486f*x-2.69169619f*shelfX1_+1.19839281f*shelfX2_+1.69065929f*shelfY1_-0.73248077f*shelfY2_;
    shelfX2_=shelfX1_; shelfX1_=x; shelfY2_=shelfY1_; shelfY1_=sh;
    float y=sh-2.f*hpX1_+hpX2_+1.99004745f*hpY1_-0.99007225f*hpY2_;
    hpX2_=hpX1_; hpX1_=sh; hpY2_=hpY1_; hpY1_=y;
    return y;
  }
  static void analyze(const Frame& frame, std::array<float,kSpectrumBins>& dst) {
    std::array<float,256> re=frame, im{};
    for(int i=1,j=0;i<256;++i){int bit=128;for(;j&bit;bit>>=1)j^=bit;j^=bit;if(i<j)std::swap(re[i],re[j]);}
    for(int len=2;len<=256;len<<=1){float angle=-6.2831853f/len;float wr0=std::cos(angle),wi0=std::sin(angle);for(int i=0;i<256;i+=len){float wr=1,wi=0;for(int j=0;j<len/2;++j){int a=i+j,b=a+len/2;float tr=wr*re[b]-wi*im[b],ti=wr*im[b]+wi*re[b];re[b]=re[a]-tr;im[b]=im[a]-ti;re[a]+=tr;im[a]+=ti;float nw=wr*wr0-wi*wi0;wi=wr*wi0+wi*wr0;wr=nw;}}}
    for(int b=0;b<kSpectrumBins;++b){int lo=std::max(1,b*4),hi=std::min(128,lo+4);float peak=0;for(int k=lo;k<hi;++k)peak=std::max(peak,std::hypot(re[k],im[k])/128.f);dst[b]=peak;}
  }
  std::array<float,19200> energy_{}; size_t pos_=0,count_=0; int window_=19200,rate_=0; float sum_=0;
  Frame fftInput_{},fftOutput_{}; int fftPos_=0,fftOutPos_=0;
  std::array<float,kSpectrumBins> inputSpectrum_{},outputSpectrum_{};
  std::array<std::atomic<float>,kSpectrumBins> inSpec_{},outSpec_{};
  float hpX1_=0,hpX2_=0,hpY1_=0,hpY2_=0,shelfX1_=0,shelfX2_=0,shelfY1_=0,shelfY2_=0;
  std::atomic<float> lufs_{-120},comp_{0},nr_{0},speech_{0},deess_{0}; std::atomic<bool> clipping_{false};
};
