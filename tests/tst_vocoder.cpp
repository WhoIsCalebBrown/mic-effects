#include "../daemon/src/vocoder.hpp"
#include <cassert>
#include <cmath>
int main() {
  Vocoder v; v.init(48000); float a[4800]{}; v.process(a, 4800, 0.f);
  for (float x : a) assert(x == 0.f);
  float dry[4800]; for (int i=0;i<4800;i++) dry[i]=std::sin(i*.07f);
  float copy[4800]; for(int i=0;i<4800;i++) copy[i]=dry[i];
  v.reset(); v.process(dry,4800,0.f); for(int i=0;i<4800;i++) assert(dry[i]==copy[i]);
  v.reset(); v.process(dry,4800,1.f); bool changed=false; for(int i=0;i<4800;i++) changed |= std::abs(dry[i]-copy[i])>1e-4f; assert(changed);
}
