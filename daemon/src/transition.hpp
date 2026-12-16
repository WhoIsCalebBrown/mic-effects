#pragma once
#include <algorithm>
// Short dezipper across changes in the live signal path. No extra buffering.
class VoiceTransition {
  int remaining = 0, length = 1;
  bool primed = false;
  float last = 0, from = 0;
public:
  void reset() { primed=false; remaining=0; last=from=0; }
  void begin(int rate) {
    if (!primed) return;
    from=last;
    remaining=length=std::max(2,rate/200);
  }
  void apply(float* x,int n) {
    if (n<=0) return;
    for (int i=0; i<n && remaining; ++i,--remaining) {
      float u=float(length-remaining)/(length-1);
      x[i]=from+(x[i]-from)*(u*u*(3-2*u));
    }
    last=x[n-1]; primed=true;
  }
};
