#include "../daemon/src/transition.hpp"
#include <cassert>
#include <cmath>
int main(){
  VoiceTransition t;
  float old[1]={.3f}; t.apply(old,1);
  t.begin(48000); float x[480]{};
  t.apply(x,83); t.apply(x+83,397);
  assert(x[0]==.3f && x[479]==0);
  for(int i=1;i<480;i++) assert(std::abs(x[i]-x[i-1])<.003f);
  t.begin(48000); t.reset(); float y[1]={-.2f}; t.apply(y,1); assert(y[0]==-.2f);
}
