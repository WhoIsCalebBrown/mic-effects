// mic-effects-server — PipeWire virtual microphone and local DSP rack.
#include <fcntl.h>
#include <pwd.h>
#include <signal.h>
#include <string.h>
#include <sys/file.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <unistd.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cctype>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <iostream>
#include <filesystem>
#include <map>
#include <mutex>
#include <set>
#include <string>
#include <thread>

#include "audio.hpp"
#include "latency.hpp"
#include "json.hpp"
#include "server.hpp"

using json = nlohmann::json;
using Clock = std::chrono::steady_clock;

namespace {

std::atomic<bool> quitting{false};
void onSignal(int) { quitting = true; }

std::string homeDir() {
  const char* value = getenv("HOME");
  if (value && *value) return value;
  passwd* pw = getpwuid(getuid());
  return pw ? pw->pw_dir : "/tmp";
}

std::string xdgDir(const char* variable, const std::string& fallback) {
  const char* value = getenv(variable);
  return value && *value ? value : fallback;
}

double nowSeconds() {
  return std::chrono::duration<double>(Clock::now().time_since_epoch()).count();
}

bool ensurePrivateDir(const std::string& path, std::string* error) {
  if (mkdir(path.c_str(), 0700) < 0 && errno != EEXIST) {
    if (error) *error = std::string("mkdir: ") + strerror(errno);
    return false;
  }
  struct stat st{};
  if (lstat(path.c_str(), &st) < 0 || !S_ISDIR(st.st_mode) || st.st_uid != getuid()) {
    if (error) *error = "runtime directory is not a directory owned by this user";
    return false;
  }
  chmod(path.c_str(), 0700);
  return true;
}

json eqToJson(const std::vector<EqBand>& bands) {
  json result = json::array();
  for (const EqBand& band : bands)
    result.push_back({{"on", band.on}, {"type", band.type}, {"freq", band.freq}, {"gain", band.gain}, {"q", band.q}});
  return result;
}

void eqFromJson(const json& value, std::vector<EqBand>& output) {
  if (!value.is_array()) return;
  output.clear();
  const auto& types = MicSettings::eqTypeNames();
  for (const auto& item : value) {
    if ((int)output.size() >= MicSettings::kMaxEqBands) break;
    if (!item.is_object()) continue;
    EqBand band;
    if (item.contains("on") && item["on"].is_boolean()) band.on = item["on"];
    if (item.contains("type") && item["type"].is_string()) band.type = item["type"];
    if (std::find(types.begin(), types.end(), band.type) == types.end()) band.type = "bell";
    auto number = [&](const char* key, float& target, float low, float high) {
      if (!item.contains(key) || !item[key].is_number()) return;
      float v = item[key].get<float>();
      if (std::isfinite(v)) target = std::clamp(v, low, high);
    };
    number("freq", band.freq, 20.f, 20000.f);
    number("gain", band.gain, -18.f, 18.f);
    number("q", band.q, .1f, 10.f);
    output.push_back(band);
  }
}

json settingsToJson(const MicSettings& s) {
  return {{"enabled", s.enabled}, {"studioMode", s.studioMode}, {"profileCpu", s.profileCpu}, {"voiceIsolation", s.voiceIsolation}, {"voiceIsolationIntensity", s.voiceIsolationIntensity},
          {"noiseGate", s.noiseGate}, {"noiseGateIntensity", s.noiseGateIntensity},
          {"autoLevel", s.autoLevel}, {"autoLevelIntensity", s.autoLevelIntensity},
          {"autoLevelRatio", s.autoLevelRatio}, {"autoLevelThreshold", s.autoLevelThreshold}, {"nrAlgorithm", s.nrAlgorithm},
          {"compRatio", s.compRatio}, {"compAttack", s.compAttack}, {"compRelease", s.compRelease}, {"compKnee", s.compKnee}, {"compAutoMakeup", s.compAutoMakeup}, {"compMakeupDb", s.compMakeupDb}, {"compPeak", s.compPeak},
          {"glueComp", s.glueComp}, {"glueCompIntensity", s.glueCompIntensity},
          {"deEsser", s.deEsser}, {"deEsserIntensity", s.deEsserIntensity},
          {"deEsserCenter", s.deEsserCenter}, {"deEsserBandwidth", s.deEsserBandwidth}, {"deEsserSensitivity", s.deEsserSensitivity},
          {"humFilter", s.humFilter}, {"speechAssist", s.speechAssist}, {"speechStrength", s.speechStrength}, {"keySuppression", s.keySuppression}, {"keyStrength", s.keyStrength}, {"floorAdapt", s.floorAdapt}, {"floorStrength", s.floorStrength}, {"highPass", s.highPass},
          {"limiter", s.limiter}, {"limiterBoost", s.limiterBoost},
          {"limiterCeiling", s.limiterCeiling}, {"limiterRelease", s.limiterRelease},
          {"truePeak", s.truePeak}, {"lookaheadLimiter", s.lookaheadLimiter},
          {"loudnessTarget", s.loudnessTarget}, {"loudnessTargetLufs", s.loudnessTargetLufs}, {"feedbackGuard", s.feedbackGuard},
          {"volume", s.volume},
          {"eq", eqToJson(s.eq)}, {"chain", s.chain}, {"voice", s.voice}, {"space", s.space},
          {"tape", s.tape}, {"ringMod", s.ringMod}, {"megaphone", s.megaphone}, {"vocoder", s.vocoder},
          {"tapeMix", s.tapeMix}, {"ringModMix", s.ringModMix}, {"megaphoneMix", s.megaphoneMix}, {"vocoderMix", s.vocoderMix},
          {"fxMicropitch",s.fxMicropitch},{"fxChorus",s.fxChorus},{"fxFlanger",s.fxFlanger},{"fxPhaser",s.fxPhaser},{"fxRotary",s.fxRotary},{"fxBitcrush",s.fxBitcrush},{"fxTube",s.fxTube},{"fxTape",s.fxTape},{"fxTransistor",s.fxTransistor},{"fxSoftClip",s.fxSoftClip},{"fxHardClip",s.fxHardClip},{"fxWavefold",s.fxWavefold},{"fxTalkbox",s.fxTalkbox},
          {"enhance", s.enhance}, {"enhanceAmount", s.enhanceAmount},
          {"enhanceDynamicEq", s.enhanceDynamicEq}, {"enhanceDynamicEqAmount", s.enhanceDynamicEqAmount},
          {"enhanceDePlosive", s.enhanceDePlosive}, {"enhanceDePlosiveAmount", s.enhanceDePlosiveAmount},
          {"enhanceDeClick", s.enhanceDeClick}, {"enhanceDeClickAmount", s.enhanceDeClickAmount},
          {"enhanceExciter", s.enhanceExciter}, {"enhanceExciterAmount", s.enhanceExciterAmount},
          {"enhanceRoomTail", s.enhanceRoomTail}, {"enhanceRoomTailAmount", s.enhanceRoomTailAmount},
          {"enhanceBands", {{"comp", s.enhanceConfig.comp}, {"eqOn", s.enhanceConfig.eqOn}, {"eqCenter", s.enhanceConfig.eqCenter}, {"eqThreshold", s.enhanceConfig.eqThreshold}, {"eqRange", s.enhanceConfig.eqRange}}},
          {"pitch", s.pitch}, {"formant", s.formant}, {"naturalTune", s.naturalTune}, {"formantPreserve", s.formantPreserve}, {"doubler", s.doubler}, {"doublerMix", s.doublerMix},
          {"slapDelay", s.slapDelay}, {"slapDelayMix", s.slapDelayMix}, {"slapDelayTime", s.slapDelayTime},
          {"longDelay", s.longDelay}, {"longDelayMix", s.longDelayMix}, {"longDelayTime", s.longDelayTime},
          {"longDelayFeedback", s.longDelayFeedback}, {"longDelayTone", s.longDelayTone},
          {"compMix", s.compMix}, {"pitchMix", s.pitchMix}, {"voiceMix", s.voiceMix}, {"spaceMix", s.spaceMix},
          {"spaceSize", s.spaceSize}, {"spaceDecay", s.spaceDecay}, {"spaceTone", s.spaceTone},
          {"spacePreDelay", s.spacePreDelay}, {"spaceMod", s.spaceMod}, {"spaceDiffusion", s.spaceDiffusion},
          {"spaceLowCut", s.spaceLowCut}, {"spaceModRate", s.spaceModRate}, {"spaceModDepth", s.spaceModDepth},
          {"tempoBpm", s.tempoBpm}, {"delaySync", s.delaySync}, {"spaceShimmerAmount", s.spaceShimmerAmount},
          {"spaceReverseAmount", s.spaceReverseAmount}, {"spaceGranularAmount", s.spaceGranularAmount},
          {"spaceFilteredEchoAmount", s.spaceFilteredEchoAmount}, {"spaceDuckAmount", s.spaceDuckAmount},
          {"autoTune", s.autoTune}, {"autoTuneSpeed", s.autoTuneSpeed}, {"autoTuneAmount", s.autoTuneAmount},
          {"autoTuneHumanize", s.autoTuneHumanize}, {"autoTuneVibrato", s.autoTuneVibrato},
          {"tuneMode", s.tuneMode}, {"tuneAttackMs", s.tuneAttackMs}, {"tuneReleaseMs", s.tuneReleaseMs},
          {"tuneVibrato", s.tuneVibrato}, {"tuneThroatLength", s.tuneThroatLength},
          {"harmony", s.harmony}, {"harmonyMix", s.harmonyMix},
          {"harmonyInterval1", s.harmonyInterval1}, {"harmonyInterval2", s.harmonyInterval2},
          {"harmonyMix2", s.harmonyMix2}, {"harmonyInterval3", s.harmonyInterval3}, {"harmonyInterval4", s.harmonyInterval4},
          {"harmonyMix3", s.harmonyMix3}, {"harmonyMix4", s.harmonyMix4},
          {"harmonyDelay1", s.harmonyDelay1}, {"harmonyDelay2", s.harmonyDelay2}, {"harmonyDelay3", s.harmonyDelay3}, {"harmonyDelay4", s.harmonyDelay4},
          {"harmonyMode", s.harmonyMode}, {"harmonyPreset", s.harmonyPreset},
          {"autoTuneKey", s.autoTuneKey}, {"autoTuneScale", s.autoTuneScale},
          {"autoTuneNotes", s.autoTuneNotes}};
}

void settingsFromJson(const json& value, MicSettings& s) {
  if (!value.is_object()) return;
  auto boolean = [&](const char* key, bool& target) {
    if (value.contains(key) && value[key].is_boolean()) target = value[key];
  };
  auto unit = [&](const char* key, float& target) {
    if (!value.contains(key) || !value[key].is_number()) return;
    float v = value[key].get<float>();
    if (std::isfinite(v)) target = std::clamp(v, 0.f, 1.f);
  };
  auto bounded = [&](const char* key, float& target, float lo, float hi) {
    if (!value.contains(key) || !value[key].is_number()) return;
    float v = value[key].get<float>(); if (std::isfinite(v)) target = std::clamp(v, lo, hi);
  };
  auto semitone = [&](const char* key, float& target) {
    if (!value.contains(key) || !value[key].is_number()) return;
    float v = value[key].get<float>();
    if (std::isfinite(v)) target = std::clamp(v, -12.f, 12.f);
  };
  auto string = [&](const char* key, std::string& target) {
    if (value.contains(key) && value[key].is_string()) target = value[key];
  };
  boolean("enabled", s.enabled); boolean("studioMode", s.studioMode); boolean("profileCpu", s.profileCpu);
  boolean("voiceIsolation", s.voiceIsolation); unit("voiceIsolationIntensity", s.voiceIsolationIntensity);
  boolean("noiseGate", s.noiseGate); unit("noiseGateIntensity", s.noiseGateIntensity);
  boolean("autoLevel", s.autoLevel);
  const bool hadLegacyAutoLevel = value.contains("autoLevelIntensity");
  const bool hadAutoLevelRatio = value.contains("autoLevelRatio");
  const bool hadAutoLevelThreshold = value.contains("autoLevelThreshold");
  unit("autoLevelIntensity", s.autoLevelIntensity);
  unit("autoLevelRatio", s.autoLevelRatio);
  if (hadAutoLevelRatio) s.compRatio = 0;
  bounded("compRatio", s.compRatio, 0.f, 20.f);
  if (s.compRatio < 1.f) s.compRatio = 0;
  unit("autoLevelThreshold", s.autoLevelThreshold);
  bounded("compAttack", s.compAttack, .1f, 100.f); bounded("compRelease", s.compRelease, 10.f, 1000.f);
  bounded("compKnee", s.compKnee, 0.f, 12.f); bounded("compMakeupDb", s.compMakeupDb, 0.f, 18.f);
  boolean("compAutoMakeup", s.compAutoMakeup); boolean("compPeak", s.compPeak);
  if (value.contains("nrAlgorithm") && value["nrAlgorithm"].is_string()) {
    const auto a = value["nrAlgorithm"].get<std::string>();
    if (a == "auto" || a == "classic" || a == "rnnoise" || a == "off") s.nrAlgorithm = a;
  }
  // Old configs and clients used one value for both knobs. Preserve their
  // sound until either of the new independent controls is explicitly set.
  if (hadLegacyAutoLevel && !hadAutoLevelRatio) s.autoLevelRatio = s.autoLevelIntensity;
  if (hadLegacyAutoLevel && !hadAutoLevelThreshold) s.autoLevelThreshold = s.autoLevelIntensity;
  boolean("glueComp", s.glueComp); unit("glueCompIntensity", s.glueCompIntensity);
  boolean("deEsser", s.deEsser); unit("deEsserIntensity", s.deEsserIntensity);
  bounded("deEsserCenter", s.deEsserCenter, 2500.f, 10000.f); bounded("deEsserBandwidth", s.deEsserBandwidth, 500.f, 8000.f);
  unit("deEsserSensitivity", s.deEsserSensitivity);
  boolean("highPass", s.highPass); boolean("humFilter", s.humFilter);
  boolean("speechAssist", s.speechAssist); unit("speechStrength", s.speechStrength);
  boolean("keySuppression", s.keySuppression); unit("keyStrength", s.keyStrength);
  boolean("floorAdapt", s.floorAdapt); unit("floorStrength", s.floorStrength);
  boolean("limiter", s.limiter); unit("limiterBoost", s.limiterBoost);
  unit("limiterCeiling", s.limiterCeiling); unit("limiterRelease", s.limiterRelease);
  boolean("truePeak", s.truePeak); boolean("lookaheadLimiter", s.lookaheadLimiter);
  boolean("loudnessTarget", s.loudnessTarget); unit("loudnessTargetLufs", s.loudnessTargetLufs);
  boolean("feedbackGuard", s.feedbackGuard);
  unit("volume", s.volume);
  string("voice", s.voice); string("space", s.space);
  if (value.contains("eq")) eqFromJson(value["eq"], s.eq);
  if (value.contains("chain") && value["chain"].is_array()) {
    const auto& names = MicSettings::stageNames();
    std::vector<std::string> chain;
    for (const auto& item : value["chain"]) {
      if (!item.is_string()) continue;
      std::string id = item;
      if (std::find(names.begin(), names.end(), id) != names.end() && std::find(chain.begin(), chain.end(), id) == chain.end()) chain.push_back(id);
    }
    // Legacy chains ran Enhance as the first part of Limit. Preserve that
    // position even when the user had moved Limit away from the end.
    if (!chain.empty() && std::find(chain.begin(), chain.end(), "enhance") == chain.end()) {
      auto limiter = std::find(chain.begin(), chain.end(), "limit");
      if (limiter != chain.end()) chain.insert(limiter, "enhance");
    }
    if (!chain.empty()) for (const auto& id : names)
      if (std::find(chain.begin(), chain.end(), id) == chain.end()) chain.push_back(id);
    s.chain = chain;
  }
  boolean("tape", s.tape); boolean("ringMod", s.ringMod); boolean("megaphone", s.megaphone); boolean("vocoder", s.vocoder);
  unit("fxMicropitch",s.fxMicropitch); unit("fxChorus",s.fxChorus); unit("fxFlanger",s.fxFlanger); unit("fxPhaser",s.fxPhaser); unit("fxRotary",s.fxRotary); unit("fxBitcrush",s.fxBitcrush); unit("fxTube",s.fxTube); unit("fxTape",s.fxTape); unit("fxTransistor",s.fxTransistor); unit("fxSoftClip",s.fxSoftClip); unit("fxHardClip",s.fxHardClip); unit("fxWavefold",s.fxWavefold); unit("fxTalkbox",s.fxTalkbox);
  unit("tapeMix", s.tapeMix); unit("ringModMix", s.ringModMix); unit("megaphoneMix", s.megaphoneMix); unit("vocoderMix", s.vocoderMix);
  boolean("enhance", s.enhance); unit("enhanceAmount", s.enhanceAmount);
  boolean("enhanceDynamicEq", s.enhanceDynamicEq); unit("enhanceDynamicEqAmount", s.enhanceDynamicEqAmount);
  boolean("enhanceDePlosive", s.enhanceDePlosive); unit("enhanceDePlosiveAmount", s.enhanceDePlosiveAmount);
  boolean("enhanceDeClick", s.enhanceDeClick); unit("enhanceDeClickAmount", s.enhanceDeClickAmount);
  boolean("enhanceExciter", s.enhanceExciter); unit("enhanceExciterAmount", s.enhanceExciterAmount);
  boolean("enhanceRoomTail", s.enhanceRoomTail); unit("enhanceRoomTailAmount", s.enhanceRoomTailAmount);
  if (value.contains("enhanceBands") && value["enhanceBands"].is_object()) {
    const auto& b=value["enhanceBands"];
    auto readFloats=[&](const char* key, auto& target, float lo, float hi) { if(!b.contains(key)||!b[key].is_array()) return; for(size_t i=0;i<std::min(target.size(),b[key].size());++i) if(b[key][i].is_number()) { float v=b[key][i].get<float>(); if(std::isfinite(v)) target[i]=std::clamp(v,lo,hi); } };
    if(b.contains("eqOn")&&b["eqOn"].is_array()) for(size_t i=0;i<std::min(size_t(2),b["eqOn"].size());++i) if(b["eqOn"][i].is_boolean()) s.enhanceConfig.eqOn[i]=b["eqOn"][i];
    readFloats("comp",s.enhanceConfig.comp,0,1); readFloats("eqCenter",s.enhanceConfig.eqCenter,80,20000); readFloats("eqThreshold",s.enhanceConfig.eqThreshold,.005f,.5f); readFloats("eqRange",s.enhanceConfig.eqRange,0,1);
  }
  semitone("pitch", s.pitch); semitone("formant", s.formant); unit("naturalTune", s.naturalTune); unit("formantPreserve", s.formantPreserve); boolean("doubler", s.doubler); unit("doublerMix", s.doublerMix);
  boolean("slapDelay", s.slapDelay); unit("slapDelayMix", s.slapDelayMix); unit("slapDelayTime", s.slapDelayTime);
  boolean("longDelay", s.longDelay); unit("longDelayMix", s.longDelayMix); unit("longDelayTime", s.longDelayTime);
  unit("longDelayFeedback", s.longDelayFeedback); unit("longDelayTone", s.longDelayTone);
  unit("compMix", s.compMix); unit("pitchMix", s.pitchMix); unit("voiceMix", s.voiceMix); unit("spaceMix", s.spaceMix);
  unit("spaceSize", s.spaceSize); unit("spaceDecay", s.spaceDecay); unit("spaceTone", s.spaceTone);
  unit("spacePreDelay", s.spacePreDelay); unit("spaceMod", s.spaceMod); unit("spaceDiffusion", s.spaceDiffusion);
  unit("spaceLowCut", s.spaceLowCut); unit("spaceModRate", s.spaceModRate);
  bounded("tempoBpm", s.tempoBpm, 40.f, 240.f);
  bounded("spaceShimmerAmount", s.spaceShimmerAmount, 0.f, 1.f);
  bounded("spaceReverseAmount", s.spaceReverseAmount, 0.f, 1.f);
  bounded("spaceGranularAmount", s.spaceGranularAmount, 0.f, 1.f);
  bounded("spaceFilteredEchoAmount", s.spaceFilteredEchoAmount, 0.f, 1.f);
  bounded("spaceDuckAmount", s.spaceDuckAmount, 0.f, 1.f);
  string("delaySync", s.delaySync);
  if (s.delaySync != "quarter" && s.delaySync != "eighth" && s.delaySync != "dottedEighth" && s.delaySync != "triplet") s.delaySync = "off";
  bool hadModDepth = value.contains("spaceModDepth");
  unit("spaceModDepth", s.spaceModDepth);
  if (!hadModDepth && value.contains("spaceMod")) s.spaceModDepth = s.spaceMod;
  boolean("autoTune", s.autoTune); unit("autoTuneSpeed", s.autoTuneSpeed); unit("autoTuneAmount", s.autoTuneAmount);
  unit("autoTuneHumanize", s.autoTuneHumanize); unit("autoTuneVibrato", s.autoTuneVibrato);
  if (value.contains("tuneMode") && value["tuneMode"].is_number_integer()) s.tuneMode = std::clamp(value["tuneMode"].get<int>(), 0, 6);
  bounded("tuneAttackMs", s.tuneAttackMs, 0.f, 200.f); bounded("tuneReleaseMs", s.tuneReleaseMs, 0.f, 500.f);
  unit("tuneVibrato", s.tuneVibrato); bounded("tuneThroatLength", s.tuneThroatLength, -6.f, 6.f);
  boolean("harmony", s.harmony); unit("harmonyMix", s.harmonyMix);
  unit("harmonyMix2", s.harmonyMix2); unit("harmonyMix3", s.harmonyMix3); unit("harmonyMix4", s.harmonyMix4);
  bounded("harmonyInterval1", s.harmonyInterval1, -12.f, 12.f); bounded("harmonyInterval2", s.harmonyInterval2, -12.f, 12.f);
  bounded("harmonyInterval3", s.harmonyInterval3, -12.f, 12.f); bounded("harmonyInterval4", s.harmonyInterval4, -12.f, 12.f);
  bounded("harmonyDelay1", s.harmonyDelay1, 0.f, 500.f); bounded("harmonyDelay2", s.harmonyDelay2, 0.f, 500.f);
  bounded("harmonyDelay3", s.harmonyDelay3, 0.f, 500.f); bounded("harmonyDelay4", s.harmonyDelay4, 0.f, 500.f);
  string("harmonyMode", s.harmonyMode); string("harmonyPreset", s.harmonyPreset);
  string("autoTuneKey", s.autoTuneKey); string("autoTuneScale", s.autoTuneScale);
  if (value.contains("autoTuneNotes") && value["autoTuneNotes"].is_array()) {
    std::vector<std::string> notes;
    const auto& choices = MicSettings::keyNames();
    for (const auto& item : value["autoTuneNotes"]) {
      if (!item.is_string()) continue;
      std::string note = item;
      if (std::find(choices.begin(), choices.end(), note) != choices.end() &&
          std::find(notes.begin(), notes.end(), note) == notes.end()) notes.push_back(note);
    }
    s.autoTuneNotes = std::move(notes);
  }

  auto oneOf = [](const std::vector<std::string>& choices, std::string& target, const char* fallback) {
    if (std::find(choices.begin(), choices.end(), target) == choices.end()) target = fallback;
  };
  oneOf({"fixed", "scale", "chord"}, s.harmonyMode, "scale"); oneOf({"custom", "gospel", "choir", "gang", "whisper"}, s.harmonyPreset, "custom");
  oneOf(MicSettings::voiceNames(), s.voice, "none");
  if (s.voice == "tape") { s.tape = true; if (!value.contains("tapeMix")) s.tapeMix = s.voiceMix; }
  if (s.voice == "ringmod") { s.ringMod = true; if (!value.contains("ringModMix")) s.ringModMix = s.voiceMix; }
  if (s.voice == "megaphone") { s.megaphone = true; if (!value.contains("megaphoneMix")) s.megaphoneMix = s.voiceMix; }
  s.voice = "none";
  oneOf(MicSettings::spaceNames(), s.space, "none");
  oneOf(MicSettings::keyNames(), s.autoTuneKey, "c");
  oneOf(MicSettings::scaleNames(), s.autoTuneScale, "chromatic");
}

struct HiddenMics {
  bool all = false;
  std::vector<std::string> nodes;
  bool operator!=(const HiddenMics& other) const { return all != other.all || nodes != other.nodes; }
};

HiddenMics readHiddenMics() {
  HiddenMics hidden;
  std::string path = xdgDir("XDG_CONFIG_HOME", homeDir() + "/.config") + "/wireplumber/wireplumber.conf.d/71-mic-effects-hide-mics.conf";
  std::ifstream input(path);
  std::string line;
  bool inNodes = false;
  while (std::getline(input, line)) {
    size_t first = line.find_first_not_of(" \t");
    if (first != std::string::npos && line.compare(first, 3, "all") == 0) {
      size_t equals = line.find('=', first + 3);
      if (equals != std::string::npos && line.find("true", equals) != std::string::npos) hidden.all = true;
    }
    if (line.find("nodes") != std::string::npos && line.find('[') != std::string::npos) inNodes = true;
    if (inNodes) {
      size_t a = line.find('"');
      size_t b = a == std::string::npos ? a : line.find('"', a + 1);
      if (b != std::string::npos) hidden.nodes.push_back(line.substr(a + 1, b - a - 1));
      if (line.find(']') != std::string::npos) inNodes = false;
    }
  }
  return hidden;
}

struct Config {
  std::string path;
  std::string label = "Microphone Effects";
  std::string source;
  std::string resolved;
  bool muted = false;
  bool listen = true;
  bool sameForAll = true;
  bool guitarixEnabled = false;
  float guitarixGain = 0.5f;
  std::string micChannel = "mono";
  MicSettings settings;
  std::map<std::string, MicSettings> settingsBySource;
  struct UserPreset {
    std::string name;
    MicSettings settings;
  };
  // This deliberately includes overrides for the built-in panel preset keys.
  // The daemon does not own that built-in list: the UI decides how to merge it.
  std::map<std::string, UserPreset> userPresets;
};

void readMixRouting(const json& value, Config& config) {
  if (value.contains("guitarixEnabled") && value["guitarixEnabled"].is_boolean())
    config.guitarixEnabled = value["guitarixEnabled"];
  if (value.contains("guitarixGain") && value["guitarixGain"].is_number()) {
    float gain = value["guitarixGain"].get<float>();
    if (std::isfinite(gain)) config.guitarixGain = std::clamp(gain, 0.f, 1.f);
  }
  if (value.contains("micChannel")) {
    const auto& channel = value["micChannel"];
    if (channel == "mono" || channel == "left" || channel == "right") config.micChannel = channel;
  }
}

bool validPresetKey(const std::string& key) {
  if (key.empty() || key.size() > 48) return false;
  for (unsigned char c : key)
    if (!(std::islower(c) || std::isdigit(c) || c == '_' || c == '-')) return false;
  return true;
}

bool validPresetName(const std::string& name) {
  // The panel limits names to 40 UTF-16 units. Four UTF-8 bytes per unit is
  // the safe upper bound, so non-ASCII names accepted by the UI stay valid.
  if (name.empty() || name.size() > 160) return false;
  for (unsigned char c : name)
    if (c < 0x20 || c == 0x7f) return false;
  return true;
}

void loadUserPreset(const std::string& key, const json& value, Config& config) {
  if (!validPresetKey(key) || !value.is_object() || !value.contains("name") ||
      !value["name"].is_string() || !validPresetName(value["name"].get<std::string>()) ||
      !value.contains("settings") || !value["settings"].is_object()) return;
  Config::UserPreset preset;
  preset.name = value["name"].get<std::string>();
  // Start from defaults so a malformed/old saved preset cannot inherit the
  // current microphone configuration. settingsFromJson clamps every field.
  settingsFromJson(value["settings"], preset.settings);
  config.userPresets[key] = std::move(preset);
}

void loadConfig(Config& config) {
  std::ifstream input(config.path);
  if (!input) return;
  try {
    json value = json::parse(input);
    readMixRouting(value, config);
    if (value.contains("label") && value["label"].is_string()) config.label = value["label"];
    if (value.contains("source") && value["source"].is_string()) config.source = value["source"];
    if (value.contains("resolved") && value["resolved"].is_string()) config.resolved = value["resolved"];
    if (value.contains("muted") && value["muted"].is_boolean()) config.muted = value["muted"];
    if (value.contains("listen") && value["listen"].is_boolean()) config.listen = value["listen"];
    if (value.contains("sameForAll") && value["sameForAll"].is_boolean()) config.sameForAll = value["sameForAll"];
    if (value.contains("settings")) settingsFromJson(value["settings"], config.settings);
    if (value.contains("settingsBySource") && value["settingsBySource"].is_object())
      for (auto& [name, item] : value["settingsBySource"].items()) {
        MicSettings settings = config.settings;
        settingsFromJson(item, settings);
        config.settingsBySource[name] = settings;
      }
    if (value.contains("userPresets")) {
      const json& presets = value["userPresets"];
      if (presets.is_array()) {
        for (const auto& preset : presets) {
          if (!preset.is_object() || !preset.contains("key") || !preset["key"].is_string()) continue;
          loadUserPreset(preset["key"].get<std::string>(), preset, config);
        }
      } else if (presets.is_object()) { // Accept an early map-shaped config too.
        for (auto& [key, preset] : presets.items()) loadUserPreset(key, preset, config);
      }
    }
  } catch (const std::exception& e) {
    fprintf(stderr, "mic-effects-server: config: %s\n", e.what());
  }
}

bool saveConfig(const Config& config) {
  json bySource = json::object();
  for (const auto& [name, settings] : config.settingsBySource) bySource[name] = settingsToJson(settings);
  json presets = json::array();
  for (const auto& [key, preset] : config.userPresets)
    presets.push_back({{"key", key}, {"name", preset.name}, {"settings", settingsToJson(preset.settings)}});
  json value = {{"schemaVersion", 2}, {"label", config.label}, {"source", config.source}, {"resolved", config.resolved},
                {"muted", config.muted}, {"listen", config.listen}, {"sameForAll", config.sameForAll},
                {"guitarixEnabled", config.guitarixEnabled}, {"guitarixGain", config.guitarixGain},
                {"micChannel", config.micChannel},
                {"settings", settingsToJson(config.settings)}, {"settingsBySource", bySource},
                {"userPresets", presets}};
  std::string directory = config.path.substr(0, config.path.rfind('/'));
  std::error_code directoryError;
  std::filesystem::create_directories(directory, directoryError);
  if (directoryError) return false;
  std::string bytes = value.dump(2) + "\n";
  std::string temporary = config.path + ".tmp.XXXXXX";
  int fd = mkstemp(temporary.data());  // 0600, exclusive, same filesystem
  if (fd < 0) return false;
  size_t offset = 0;
  while (offset < bytes.size()) {
    ssize_t n = write(fd, bytes.data()+offset, bytes.size()-offset);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) break;
    offset += size_t(n);
  }
  bool ok = offset == bytes.size() && fsync(fd) == 0;
  if (close(fd) != 0) ok = false;
  // Keep the previous inode until the next successful replacement. A hard
  // link cannot expose a half-written backup, and rename never truncates it.
  const std::string backup = config.path + ".bak";
  const std::string previous = temporary + ".previous";
  if (ok && link(config.path.c_str(), previous.c_str()) == 0) {
    ok = rename(previous.c_str(), backup.c_str()) == 0;
    unlink(previous.c_str());
  } else if (ok && errno != ENOENT) ok = false;
  if (ok) ok = rename(temporary.c_str(), config.path.c_str()) == 0;
  if (!ok) unlink(temporary.c_str());
  return ok;
}

class Daemon {
 public:
  explicit Daemon(Config config) : config_(std::move(config)) {}

  int run() {
    std::string runtime = xdgDir("XDG_RUNTIME_DIR", "/tmp") + "/mic-effects";
    std::string error;
    if (!ensurePrivateDir(runtime, &error)) { fprintf(stderr, "mic-effects-server: %s\n", error.c_str()); return 1; }
    int lock = open((runtime + "/lock").c_str(), O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (lock < 0 || flock(lock, LOCK_EX | LOCK_NB) < 0) { fprintf(stderr, "mic-effects-server: another instance is running\n"); return 3; }
    if (!server_.start(runtime + "/ctl.sock", [this](int c, const std::string& r) { return handle(c, r); },
                       [this](int c) { clientClosed(c); }, &error)) {
      fprintf(stderr, "mic-effects-server: control socket: %s\n", error.c_str());
      return 1;
    }
    if (!audio_.start(config_.label, &error)) fprintf(stderr, "mic-effects-server: %s\n", error.c_str());
    {
      std::lock_guard<std::mutex> guard(mutex_);
      status_ = audio_.started() ? "ok" : error;
      hidden_ = readHiddenMics();
      pushSettings();
    }
    fprintf(stderr, "mic-effects-server: ready (socket %s/ctl.sock)\n", runtime.c_str());
    auto last = Clock::now();
    while (!quitting) {
      std::this_thread::sleep_for(std::chrono::milliseconds(50));
      auto now = Clock::now();
      if (now - last < std::chrono::milliseconds(250)) continue;
      last = now;
      std::string newStatus = audio_.maintain(nowSeconds());
      HiddenMics newHidden = readHiddenMics();
      bool publish = dirty_.exchange(false);
      {
        std::lock_guard<std::mutex> guard(mutex_);
        bool available = audio_.guitarixAvailable();
        if (available != guitarixAvailable_) { guitarixAvailable_ = available; publish = true; }
        if (newStatus != status_) { status_ = newStatus; publish = true; }
        if (newHidden != hidden_) { hidden_ = std::move(newHidden); publish = true; }
        std::string selected = selectedSource();
        if (selected != lastSource_ || effectiveSettings() != lastSettings_) { pushSettings(); publish = true; }
        if (monitor_) publish = true;
        if (restart_) {
          restart_ = false;
          audio_.start(config_.label, &error);
          status_ = audio_.started() ? "ok" : error;
          pushSettings();
          publish = true;
        }
      }
      if (publish) server_.broadcast(stateJson().dump());
    }
    audio_.stop();
    server_.stop();
    close(lock);
    return 0;
  }

 private:
  std::string selectedSource() {
    if (!config_.source.empty()) return config_.source;
    std::string current = audio_.currentSource().name;
    if (!current.empty() && current != config_.resolved) { config_.resolved = current; saveConfig(config_); }
    return config_.resolved;
  }

  MicSettings& effectiveSettings(bool create = false) {
    std::string name = selectedSource();
    if (config_.sameForAll || name.empty()) return config_.settings;
    auto found = config_.settingsBySource.find(name);
    if (found == config_.settingsBySource.end()) {
      if (!create) return config_.settings;
      found = config_.settingsBySource.emplace(name, config_.settings).first;
    }
    return found->second;
  }

  bool muted() const { return holdClient_ >= 0 ? holdMuted_ : config_.muted; }

  void pushSettings() {
    audio_.setMuted(muted());
    audio_.setListen(config_.listen && monitor_);
    audio_.setSource(config_.source);
    audio_.setGuitarixMix(config_.guitarixEnabled, config_.guitarixGain, config_.micChannel);
    auto applied = effectiveSettings();
    if (!midiNotes_.empty()) applied.autoTuneNotes = midiNotes_;
    audio_.setSettings(applied);
    lastSource_ = selectedSource();
    lastSettings_ = effectiveSettings();
  }

  bool hidden(const std::string& name) const {
    return hidden_.all || std::find(hidden_.nodes.begin(), hidden_.nodes.end(), name) != hidden_.nodes.end();
  }

  json stateJson() {
    std::lock_guard<std::mutex> guard(mutex_);
    json sources = json::array();
    for (const auto& source : audio_.sources())
      sources.push_back({{"name", source.name}, {"description", source.description}, {"bluetooth", source.bluetooth}, {"hidden", hidden(source.name)}});
    MicSourceInfo source = audio_.currentSource();
    json preSpectrum = audio_.metrics().spectrum(), postSpectrum = audio_.metrics().outputSpectrum();
    json userPresets = json::array();
    for (const auto& [key, preset] : config_.userPresets)
      userPresets.push_back({{"key", key}, {"name", preset.name}, {"settings", settingsToJson(preset.settings)}});
    const auto& settings = effectiveSettings();
    bool neuralWanted = settings.voiceIsolation && (settings.nrAlgorithm == "rnnoise" ||
        (settings.studioMode && settings.nrAlgorithm == "auto"));
    bool fallback = settings.enabled && ((settings.studioMode && audio_.rate() != 48000) ||
        (neuralWanted && (audio_.rate() != 48000 || !audio_.noiseReady())));
    json mic = {{"processingFallback", fallback}, {"label", config_.label}, {"node", AudioEngine::kNodeName},
                {"source", {{"name", source.name}, {"description", source.description}, {"bluetooth", source.bluetooth}}},
                {"sources", sources}, {"wanted", config_.source}, {"status", status_},
                {"active", audio_.active()}, {"consumers", audio_.consumers()}, {"capturing", audio_.capturing()},
                {"muted", muted()}, {"midiNotes", midiNotes_}, {"listen", config_.listen}, {"listening", audio_.listening()},
                {"guitarixEnabled", config_.guitarixEnabled}, {"guitarixGain", config_.guitarixGain},
                {"micChannel", config_.micChannel}, {"guitarixAvailable", guitarixAvailable_},
                {"inLevel", audio_.inLevel()}, {"outLevel", audio_.outLevel()}, {"rate", audio_.rate()},
                {"targetNote", audio_.targetNote()}, {"pitchHz", audio_.pitchHz()}, {"correctedPitchHz", audio_.correctedPitchHz()},
                {"pitchConfidence", audio_.pitchConfidence()},
                {"momentaryDbfs", audio_.momentaryDbfs()}, {"clipping", audio_.clipping()},
                {"momentaryLufs", audio_.metrics().momentaryLufs()}, {"preSpectrum", preSpectrum}, {"postSpectrum", postSpectrum},
                {"compressorReductionDb", audio_.metrics().compressorReductionDb()},
                {"noiseReductionDb", audio_.metrics().noiseReductionDb()}, {"speechProbability", audio_.metrics().speechProbability()},
                {"deEsserReductionDb", audio_.metrics().deEsserReductionDb()},
                {"estimatedLatencyMs", std::round(1000.0 * reportedLatencySamples(settings, audio_.rate(), audio_.noiseReady()) / std::max(1, audio_.rate()))},
                {"playbackUnderrunSamples", audio_.playbackUnderrunSamples()},
                {"diagnostics", [&] { const auto d = audio_.diagnostics(); json stages = json::array(); for (size_t i = 0; i < d.stageUs.size(); ++i) stages.push_back({{"name", MicSettings::stageNames()[i]}, {"us", d.stageUs[i]}}); return json{{"peakDbfs", d.peakDbfs}, {"blockMs", d.blockMs}, {"discontinuities", d.discontinuities}, {"silentBlocks", d.dropouts}, {"blockCount", d.blockCount}, {"stageUs", stages}, {"protected", settings.limiter || settings.truePeak}}; }()},
                {"hideAll", hidden_.all}, {"sameForAll", config_.sameForAll},
                {"settings", settingsToJson(effectiveSettings())}, {"eqTypes", MicSettings::eqTypeNames()},
                {"stages", MicSettings::stageNames()}, {"voices", MicSettings::voiceNames()},
                {"spaces", MicSettings::spaceNames()}, {"tuneKeys", MicSettings::keyNames()},
                {"tuneScales", MicSettings::scaleNames()}, {"userPresets", userPresets}};
    return {{"type", "state"}, {"mic", mic}};
  }

  void clientClosed(int client) {
    std::lock_guard<std::mutex> guard(mutex_);
    if (client == holdClient_) {
      holdClient_ = -1;
      audio_.setMuted(muted());
      dirty_ = true;
    }
    if (client == midiClient_) {
      midiClient_ = -1;
      midiNotes_.clear();
      pushSettings();
      dirty_ = true;
    }
    if (!meterClients_.erase(client)) return;
    monitor_ = !meterClients_.empty();
    audio_.setMonitor(monitor_);
    audio_.setListen(config_.listen && monitor_);
    dirty_ = true;
  }

  std::string handle(int client, const std::string& request) {
    static const std::string ok = R"({"type":"ok"})";
    auto failure = [](const char* message) { return json{{"type", "error"}, {"error", message}}.dump(); };
    json value = json::parse(request, nullptr, false);
    if (!value.is_object() || !value.contains("cmd") || !value["cmd"].is_string()) return failure("missing cmd");
    std::string command = value["cmd"];
    if (command == "get" || command == "status") return stateJson().dump();
    if (command == "quit") { quitting = true; return ok; }
    std::lock_guard<std::mutex> guard(mutex_);
    if (command == "micpreview") {
      bool on = value.contains("on") && value["on"].is_boolean() && value["on"];
      if (on) meterClients_.insert(client); else meterClients_.erase(client);
      monitor_ = !meterClients_.empty();
      audio_.setMonitor(monitor_);
      audio_.setListen(config_.listen && monitor_);
      dirty_ = true;
      return ok;
    }
    if (command == "micclipreset") { audio_.clearClip(); dirty_ = true; return ok; }
    if (command == "holdMute") {
      if (!value.contains("muted") || !value["muted"].is_boolean()) return failure("missing mute state");
      if (holdClient_ >= 0 && holdClient_ != client) return failure("mute already held");
      holdClient_ = client;
      holdMuted_ = value["muted"];
      audio_.setMuted(muted());
      dirty_ = true;
      return ok;
    }
    if (command == "midiNotes") {
      if (!value.contains("notes") || !value["notes"].is_array() || value["notes"].size() > 12)
        return failure("invalid note list");
      if (midiClient_ >= 0 && midiClient_ != client) return failure("MIDI already in use");
      MicSettings update;
      settingsFromJson(json{{"autoTuneNotes", value["notes"]}}, update);
      if (update.autoTuneNotes.size() != value["notes"].size()) return failure("invalid MIDI note");
      midiNotes_ = update.autoTuneNotes;
      midiClient_ = midiNotes_.empty() ? -1 : client;
      pushSettings();
      dirty_ = true;
      return ok;
    }
    Config before = config_;
    const bool wasRestarting = restart_;
    auto commit = [&]() -> std::string {
      dirty_ = true;
      if (!saveConfig(config_)) {
        // A failed save must never cause a requested privacy mute to fail.
        bool keepMute = config_.muted;
        config_ = std::move(before);
        config_.muted |= keepMute;
        restart_ = wasRestarting;
        audio_.setMuted(muted());
        return failure("Cannot save microphone configuration; check disk space and permissions");
      }
      pushSettings();
      return ok;
    };
    if (command == "micreset") {
      effectiveSettings(true) = MicSettings();
      return commit();
    }
    if (command == "presetPack") {
      if (!value.contains("presets") || !value["presets"].is_array() || value["presets"].empty() ||
          value["presets"].size() > 100) return failure("expected 1-100 presets");
      Config next = config_;
      for (const auto& item : value["presets"]) {
        if (!item.is_object() || !item.contains("key") || !item["key"].is_string() ||
            !item.contains("settings") || item["settings"].empty()) return failure("invalid pack entry");
        const auto key = item["key"].get<std::string>();
        if (next.userPresets.count(key)) return failure("preset already exists in library or pack");
        loadUserPreset(key, item, next);
        if (!next.userPresets.count(key)) return failure("invalid pack entry");
      }
      config_.userPresets.swap(next.userPresets);
      return commit();
    }
    if (command == "presetSave" || command == "presetImport") {
      if (!value.contains("key") || !value["key"].is_string() || !validPresetKey(value["key"].get<std::string>()))
        return failure("invalid preset key");
      if (!value.contains("name") || !value["name"].is_string() || !validPresetName(value["name"].get<std::string>()))
        return failure("invalid preset name");
      Config::UserPreset preset;
      preset.name = value["name"].get<std::string>();
      // Commands on a client's socket are ordered. Snapshotting here means a
      // knob move immediately followed by Save includes that move even before
      // the panel receives the daemon's next state broadcast.
      if (command == "presetImport") {
        if (!value.contains("settings") || !value["settings"].is_object() || value["settings"].empty())
          return failure("invalid imported settings");
        if (config_.userPresets.count(value["key"].get<std::string>())) return failure("preset already exists");
        settingsFromJson(value["settings"], preset.settings);
      } else preset.settings = effectiveSettings();
      config_.userPresets[value["key"].get<std::string>()] = std::move(preset);
      return commit();
    }
    if (command == "presetRename") {
      if (!value.contains("key") || !value["key"].is_string() || !validPresetKey(value["key"].get<std::string>()))
        return failure("invalid preset key");
      if (!value.contains("name") || !value["name"].is_string() || !validPresetName(value["name"].get<std::string>()))
        return failure("invalid preset name");
      auto found = config_.userPresets.find(value["key"].get<std::string>());
      if (found == config_.userPresets.end()) return failure("preset not found");
      found->second.name = value["name"].get<std::string>();
      return commit();
    }
    if (command == "presetDelete") {
      if (!value.contains("key") || !value["key"].is_string() || !validPresetKey(value["key"].get<std::string>()))
        return failure("invalid preset key");
      if (!config_.userPresets.erase(value["key"].get<std::string>())) return failure("preset not found");
      return commit();
    }
    if (command != "set" || !value.contains("mic") || !value["mic"].is_object()) return failure("unknown command");
    const json& mic = value["mic"];
    readMixRouting(mic, config_);
    if (mic.contains("sameForAll") && mic["sameForAll"].is_boolean()) {
      bool same = mic["sameForAll"];
      if (!same && config_.sameForAll && !selectedSource().empty()) config_.settingsBySource[selectedSource()] = config_.settings;
      if (same && !config_.sameForAll) config_.settings = effectiveSettings();
      config_.sameForAll = same;
    }
    if (mic.contains("label") && mic["label"].is_string()) {
      std::string label = mic["label"];
      bool printable = !label.empty() && label.size() <= 64 && std::all_of(label.begin(), label.end(), [](unsigned char c) { return c >= 0x20 && c != 0x7f; });
      if (printable && label != config_.label) { config_.label = label; restart_ = true; }
    }
    if (mic.contains("source") && mic["source"].is_string()) config_.source = mic["source"];
    if (mic.contains("muted") && mic["muted"].is_boolean()) {
      holdClient_ = -1;  // an explicit user command supersedes a temporary hold
      config_.muted = mic["muted"];
    }
    if (mic.contains("listen") && mic["listen"].is_boolean()) config_.listen = mic["listen"];
    if (mic.contains("settings") && mic["settings"].is_object()) settingsFromJson(mic["settings"], effectiveSettings(true));
    return commit();
  }

  int holdClient_ = -1, midiClient_ = -1;
  bool holdMuted_ = false;
  std::vector<std::string> midiNotes_;
  Config config_;
  AudioEngine audio_;
  ControlServer server_;
  std::mutex mutex_;
  std::set<int> meterClients_;
  bool monitor_ = false;
  bool restart_ = false;
  bool guitarixAvailable_ = false;
  std::string status_ = "starting";
  HiddenMics hidden_;
  std::string lastSource_;
  MicSettings lastSettings_;
  std::atomic<bool> dirty_{true};
};

int client(const std::string& socketPath, const json& request) {
  sockaddr_un address{};
  if (socketPath.size() >= sizeof(address.sun_path)) return 1;
  int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
  address.sun_family = AF_UNIX;
  strncpy(address.sun_path, socketPath.c_str(), sizeof(address.sun_path) - 1);
  if (connect(fd, (sockaddr*)&address, sizeof address) < 0) { fprintf(stderr, "mic-effects-server: daemon not running\n"); return 1; }
  std::string message = request.dump() + "\n";
  send(fd, message.data(), message.size(), MSG_NOSIGNAL);
  timeval timeout{5, 0};
  setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof timeout);
  std::string buffer;
  char chunk[8192];
  while (true) {
    ssize_t count = recv(fd, chunk, sizeof chunk, 0);
    if (count <= 0) break;
    buffer.append(chunk, count);
    size_t newline = buffer.find('\n');
    if (newline != std::string::npos) { printf("%s\n", buffer.substr(0, newline).c_str()); close(fd); return 0; }
  }
  close(fd);
  return 1;
}

}  // namespace

int main(int argc, char** argv) {
  std::string command = argc > 1 ? argv[1] : "run";
  if (command == "render" || command == "render-aligned") {
    std::string line;
    if (!std::getline(std::cin, line)) return 2;
    json settings;
    try { settings = json::parse(line); } catch (...) { return 2; }
    MicSettings s;
    settingsFromJson(settings, s);
    MicProcessor processor;
    constexpr int rate = 48000;
    processor.setRate(rate);
    processor.setSettings(s);
    // Resolve the actual engine here, including fallback. Skip priming
    // samples and flush the same number of zeros to preserve take length.
    const unsigned delay = command == "render-aligned" ? reportedLatencySamples(s, rate, processor.noiseReady()) : 0;
    unsigned skip = delay;
    std::vector<float> buffer(1024);
    auto render = [&](unsigned count) {
      processor.process(buffer.data(), count);
      const unsigned drop = std::min(skip, count);
      skip -= drop;
      std::cout.write(reinterpret_cast<const char*>(buffer.data() + drop), (count-drop)*sizeof(float));
    };
    while (std::cin) {
      std::cin.read(reinterpret_cast<char*>(buffer.data()), buffer.size() * sizeof(float));
      unsigned count = std::cin.gcount() / sizeof(float);
      if (!count) break;
      render(count);
    }
    for (unsigned remaining = delay; remaining;) {
      const unsigned count = std::min<unsigned>(remaining, buffer.size());
      std::fill_n(buffer.begin(), count, 0.f);
      render(count);
      remaining -= count;
    }
    return std::cout ? 0 : 1;
  }
  std::string runtime = xdgDir("XDG_RUNTIME_DIR", "/tmp") + "/mic-effects/ctl.sock";
  if (command == "status") return client(runtime, {{"cmd", "get"}});
  if (command == "quit") return client(runtime, {{"cmd", "quit"}});
  if (command != "run") {
    fprintf(stderr, "usage: mic-effects-server [run|status|quit|render|render-aligned]\n");
    return 2;
  }
  signal(SIGINT, onSignal);
  signal(SIGTERM, onSignal);
  signal(SIGPIPE, SIG_IGN);
  Config config;
  config.path = xdgDir("XDG_CONFIG_HOME", homeDir() + "/.config") + "/mic-effects/config.json";
  loadConfig(config);
  Daemon daemon(std::move(config));
  return daemon.run();
}
