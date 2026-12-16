#include "../daemon/src/mic.hpp"
#include <cassert>

int main() {
  MicSettings settings;
  assert(!settings.harmony);
  assert(settings.harmonyMix3 == 0.f && settings.harmonyMix4 == 0.f);
  assert(settings.harmonyDelay3 == 0.f && settings.harmonyDelay4 == 0.f);
  assert(settings.harmonyMode == "scale");
}
