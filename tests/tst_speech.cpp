#include "../daemon/src/speech.hpp"
#include <algorithm>
#include <array>
#include <cassert>
#include <cmath>
#include <vector>

static void pairedDelay(int delay) {
  constexpr int total = 7000;
  std::vector<float> raw(total, 0.f), post(total, 0.f);
  for (int at : {300, 1800, 4200, 6200}) raw[at] = .0012f;
  // Emulate the denoiser's output timeline; each post sample corresponds to
  // raw[output index - delay]. A click must attenuate at that exact offset.
  for (int i = delay; i < total; ++i) post[i] = raw[i - delay];
  SpeechProcessor whole;
  whole.setRawDelaySamples(delay);
  whole.observeRaw(raw.data(), total, true, 1.f);
  const float clickAt = std::fabs(post[300 + delay]);
  whole.process(post.data(), total, .05f, false, true, false, .5f, 1.f, .5f);
  assert(std::fabs(post[300 + delay]) < clickAt * .9f);

  std::vector<float> chunkRaw(total, 0.f), chunkPost(total, 0.f);
  for (int at : {300, 1800, 4200, 6200}) chunkRaw[at] = .0012f;
  for (int i = delay; i < total; ++i) chunkPost[i] = chunkRaw[i - delay];
  SpeechProcessor chunked;
  chunked.setRawDelaySamples(delay);
  const int chunks[] = {17, 251, 409, 73, 1021};
  int pos = 0, ci = 0;
  while (pos < total) {
    int n = std::min(chunks[ci++ % 5], total - pos);
    chunked.observeRaw(chunkRaw.data() + pos, n, true, 1.f);
    chunked.process(chunkPost.data() + pos, n, .05f, false, true, false, .5f, 1.f, .5f);
    pos += n;
  }
  for (int i = 0; i < total; ++i) assert(std::fabs(chunkPost[i] - post[i]) < 1e-7f);
}

int main() {
  SpeechProcessor switched;
  std::array<float, 256> samples{};
  switched.observeRaw(samples.data(), 256, false);
  switched.process(samples.data(), 256, 0, false, false, false);
  samples[42] = .003f;
  switched.observeRaw(samples.data(), 256, true);
  switched.process(samples.data(), 256, 0, false, true, false);
  assert(samples[42] < .00299f);
  pairedDelay(1440);
  pairedDelay(2047);
  SpeechProcessor p;
  std::vector<float> voice(4800);
  for (int i = 0; i < (int)voice.size(); ++i)
    voice[i] = .002f * std::sin(2.f * 3.14159265f * 180.f * i / 48000.f);
  p.observeRaw(voice.data(), (int)voice.size(), true, .5f);
  assert(!p.keyActivity());
  std::vector<float> quietKeys(2400, 0.f);
  quietKeys[2200] = .001f;
  p.reset();
  p.observeRaw(quietKeys.data(), quietKeys.size(), true, .5f);
  assert(p.keyActivity());

  // Below-threshold post-NR clicks still use the aligned raw event.
  std::array<float, 4096> raw{}, post{};
  raw[2000] = .0012f;
  post[2000 + 1440] = .0002f;
  SpeechProcessor q;
  q.setRawDelaySamples(1440);
  q.observeRaw(raw.data(), raw.size(), true, .8f);
  q.process(post.data(), post.size(), .02f, false, true, false, .5f, .8f, .5f);
  assert(post[3440] < .0002f);

  // Each option at zero strength is an exact bypass, including filter state.
  std::array<float, 128> dry{};
  for (int i = 0; i < 128; ++i) dry[i] = .03f * std::sin(i * .17f);
  const auto original = dry;
  SpeechProcessor z;
  z.process(dry.data(), dry.size(), 0.f, true, true, true, 0.f, 0.f, 0.f);
  assert(dry == original);

  // A strong speech frame protects its trailing 80 ms from key/floor ducking.
  SpeechProcessor ending;
  ending.setRawDelaySamples(0);
  std::array<float, 5000> endingRaw{}, endingOut{};
  endingRaw[500] = .0012f;
  ending.observeRaw(endingRaw.data(), endingRaw.size(), true, 1.f);
  endingOut.fill(.001f);
  ending.process(endingOut.data(), 100, .9f, false, true, true, .5f, 1.f, 1.f);
  ending.process(endingOut.data() + 100, 4900, .05f, false, true, true, .5f, 1.f, 1.f);
  assert(endingOut[500] == .001f);

  // Stationary broadband room noise learns independent band floors and is
  // reduced without ever creating gain above unity.
  SpeechProcessor floor;
  std::array<float, 480> fan{};
  for (int i = 0; i < 480; ++i) fan[i] = .02f * std::sin(i * .19f) + .01f * std::sin(i * .73f);
  float in = 0.f, out = 0.f;
  for (int frame = 0; frame < 120; ++frame) {
    auto block = fan;
    for (float v : block) in += std::fabs(v);
    floor.process(block.data(), block.size(), .01f, false, false, true, .5f, .5f, 1.f);
    for (float v : block) {
      out += std::fabs(v);
      assert(std::fabs(v) < .04f);
    }
  }
  assert(out < in * .98f);
}
