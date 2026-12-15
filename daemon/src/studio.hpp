#pragma once
#include <array>
#include <atomic>
#include <memory>
#include <rnnoise.h>

// At 48 kHz, a 20 ms analysis window advances every 5 ms. Pad to a
// power of two so the legacy rack and Studio can share the same FFT.
class StudioDeEsser {
public:
  StudioDeEsser();
  void reset();
  void process(float* x, int n, float amount, float centerHz = 5200.f, float bandwidthHz = 4000.f, float sensitivity = 0.5f);
  float reductionDb() const { return reductionDb_; }
private:
  static constexpr int N = 960, H = 240, F = 1024;
  std::array<float, N> input{}, output{}, window{};
  std::array<float, F> re{}, im{};
  std::array<float, F/2+1> weight{};
  int pos = 0, hold = 0;
  float envelope = 0;
  float reductionDb_ = 0;
  void frame(float amount, float centerHz, float bandwidthHz, float sensitivity);
};

class StudioDynamics {
public:
  StudioDynamics();
  void reset();
  void resetExpander();
  void resetCompressor();
  void denoise(float* x, int n, float wet);
  void expand(float* x, int n, float thresholdDb);
  void compress(float* x, int n, float thresholdDb, float ratio, float attackMs = 1.25f, float releaseMs = 37.5f,
                float kneeDb = 9.54242f, bool autoMakeup = true, float makeupDb = 0.f, bool peak = false);
  float reductionDb() const { return reductionDb_; }
  float noiseReductionDb() const { return noiseReductionDb_; }
  float speechProbability() const { return speechProbability_; }
  bool readyForNoise() const { return ready; }
private:
  // The model is allocated at processor construction, never per callback.
  std::unique_ptr<DenoiseState, decltype(&rnnoise_destroy)> model{rnnoise_create(nullptr), rnnoise_destroy};
  static constexpr int H = 480;
  std::atomic<bool> ready{false};
  std::array<float, H> input{}, output{}, delayed{}, previous{}, lookahead{};
  int pos = 0, gatePos = 0;
  float meanSquare = 0, gateSum = 0, gain = 1, step = 0;
  std::array<float, 7> levels{};
  float reductionDb_ = 0, noiseReductionDb_ = 0, speechProbability_ = 0;
};
