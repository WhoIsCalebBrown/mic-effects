#include "../daemon/src/speech.hpp"
#include <array>
#include <cassert>
#include <cmath>
int main() {
  SpeechProcessor p;
  std::array<float, 480> speech{};
  for (int i=0;i<480;i++) speech[i]=0.2f*std::sin(2.f*3.14159265f*180.f*i/48000.f);
  auto before=speech;
  p.process(speech.data(), speech.size(), .95f, true, false, false);
  float ratio=0;
  for(int i=0;i<480;i++) ratio += std::fabs(speech[i])/(std::fabs(before[i])+1e-6f);
  assert(ratio/480 > .7f);
  p.reset();
  std::array<float,480> transient{}; transient[100]=.8f;
  p.process(transient.data(), transient.size(), .05f, false, true, false);
  assert(std::fabs(transient[100]) < .8f);
  p.reset();
  std::array<float,480> noise{}; noise.fill(.02f);
  for(int i=0;i<100;i++) p.process(noise.data(),noise.size(),.01f,false,false,true);
  assert(std::fabs(noise.back()) < .02f);
}
