#include <cassert>
#include "../daemon/src/mic.hpp"
int main() {
  MicSettings s;
  assert(s.tempoBpm == 120.0f);
  assert(s.spaceShimmerAmount == 0.0f && s.spaceReverseAmount == 0.0f);
  assert(s.spaceGranularAmount == 0.0f && s.spaceFilteredEchoAmount == 0.0f);
  assert(s.spaceDuckAmount == 0.0f);
  MicSettings other = s; other.tempoBpm = 121; assert(other != s);
}
