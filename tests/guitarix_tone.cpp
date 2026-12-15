// Emulate Guitarix's two final JACK ports for tst_guitarix_mix.py.
#include <jack/jack.h>

#include <cmath>
#include <unistd.h>

struct ToneSource {
  jack_port_t* ports[2];
  double rate;
  unsigned long long sample = 0;
};

static int process(jack_nframes_t frames, void* data) {
  auto& source = *static_cast<ToneSource*>(data);
  constexpr double frequencies[] = {880., 1320.};
  for (int ch = 0; ch < 2; ++ch) {
    auto* samples = static_cast<float*>(jack_port_get_buffer(source.ports[ch], frames));
    const double step = 2. * M_PI * frequencies[ch] / source.rate;
    for (jack_nframes_t i = 0; i < frames; ++i)
      samples[i] = static_cast<float>(0.2 * std::sin(step * (source.sample + i)));
  }
  source.sample += frames;
  return 0;
}

int main() {
  jack_client_t* client = jack_client_open("gx_head_fx", JackNoStartServer, nullptr);
  if (!client) return 1;
  ToneSource source{{}, static_cast<double>(jack_get_sample_rate(client))};
  source.ports[0] = jack_port_register(client, "out_0", JACK_DEFAULT_AUDIO_TYPE, JackPortIsOutput, 0);
  source.ports[1] = jack_port_register(client, "out_1", JACK_DEFAULT_AUDIO_TYPE, JackPortIsOutput, 0);
  if (!source.ports[0] || !source.ports[1] || jack_set_process_callback(client, process, &source)
      || jack_activate(client)) return 1;
  for (;;) pause();
}
