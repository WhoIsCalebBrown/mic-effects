#include "../daemon/src/enhance.hpp"
#include <cassert>
#include <cmath>
#include <vector>
static double diff(const std::vector<float>& a,const std::vector<float>& b){double d=0;for(size_t i=0;i<a.size();++i)d+=std::fabs(a[i]-b[i]);return d;}
int main() {
  EnhanceProcessor p; p.setRate(48000);
  std::vector<float> x(4800, .2f), original=x;
  p.process(x.data(), (int)x.size(), false, .5f);
  assert(x == original);
  p.reset(); p.process(x.data(), (int)x.size(), true, 1.f);
  assert(diff(x,original)>1.0);
  p.reset(); std::vector<float> peak(128, 2.f);
  p.process(peak.data(), (int)peak.size(), true, 1.f);
  for (float v: peak) assert(std::isfinite(v) && std::fabs(v) <= 1.f);
  auto signal=std::vector<float>(4096); for(size_t i=0;i<signal.size();++i) signal[i]=.18f*std::sin(float(i)*.08f);
  auto changed=signal; p.reset(); p.process(changed.data(),changed.size(),false,0.f,true,.7f,false,0.f,false,0.f,false,0.f,false,0.f);
  assert(diff(changed,signal)>0.01); // selectable dynamic EQ
  changed=signal; p.reset(); p.process(changed.data(),changed.size(),false,0.f,false,0.f,true,.7f,false,0.f,false,0.f,false,0.f);
  assert(diff(changed,signal)>0.01); // exciter
  changed=signal; p.reset(); p.process(changed.data(),changed.size(),false,0.f,false,0.f,false,0.f,true,.7f,false,0.f,false,0.f);
  assert(diff(changed,signal)>0.01); // room tail attenuation
  changed=signal; changed[1800]=1.f; p.reset(); p.process(changed.data(),changed.size(),false,0.f,false,0.f,false,0.f,false,0.f,true,.8f,false,0.f);
  assert(std::fabs(changed[1800])<1.f); // de-click transient control
  changed=std::vector<float>(4096, .004f); p.reset();
  p.process(changed.data(),changed.size(),false,0.f,false,0.f,false,0.f,false,0.f,false,0.f,true,1.f);
  assert(std::fabs(changed.back()) < .004f); // room tail is attenuated
}
