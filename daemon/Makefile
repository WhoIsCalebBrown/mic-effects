CXX ?= g++
CXXFLAGS ?= -O2 -g0 -std=c++17 -Wall -Wextra -Wno-unused-parameter
CXXFLAGS += -Isrc -Ithird_party $(shell pkg-config --cflags libpipewire-0.3)
LDFLAGS += $(shell pkg-config --libs libpipewire-0.3) -lpthread -lrnnoise

BUILD ?= build
SRC := src/main.cpp src/audio.cpp src/mic.cpp src/server.cpp
OBJ := $(patsubst src/%.cpp,$(BUILD)/%.o,$(SRC))
BIN := $(BUILD)/mic-effects-server

all: $(BIN)

TESTS := $(patsubst ../tests/%.cpp,$(BUILD)/%,$(wildcard ../tests/tst_*.cpp))
test: $(TESTS)
	@set -e; for test in $(TESTS); do echo "Running $$test"; "$$test"; done

# Optional end-to-end audio test using an isolated PipeWire and JACK session.
test-guitarix: $(BIN) $(BUILD)/guitarix-tone
	dbus-run-session -- python3 ../tests/tst_guitarix_mix.py "$(BIN)" "$(BUILD)/guitarix-tone"

$(BUILD)/guitarix-tone: ../tests/guitarix_tone.cpp
	@mkdir -p $(BUILD)
	$(CXX) $(CXXFLAGS) -o $@ $< $(shell pkg-config --cflags --libs jack)

$(BUILD)/tst_%: ../tests/tst_%.cpp $(BUILD)/mic.o src/*.hpp
	@mkdir -p $(BUILD)
	$(CXX) $(CXXFLAGS) -o $@ $< $(BUILD)/mic.o -lrnnoise

$(BIN): $(OBJ)
	$(CXX) -o $@ $^ $(LDFLAGS)

$(BUILD)/%.o: src/%.cpp src/*.hpp
	@mkdir -p $(BUILD)
	$(CXX) $(CXXFLAGS) -c -o $@ $<

clean:
	rm -rf $(BUILD)

.PHONY: all clean test test-guitarix
