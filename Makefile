.PHONY: build run demo test install install-user clean

PREFIX ?= /opt/redoubt
HLC ?= hlc
OPT ?= -O2
BIN := build/redoubt
INCLUDES := -I src

build:
	@mkdir -p build
	$(HLC) build $(OPT) $(INCLUDES) -o $(BIN)

run: build
	./$(BIN) $(ARGS)

demo: build
	./$(BIN) --demo

test:
	$(HLC) test $(INCLUDES) tests/core_test.hln
	$(HLC) test $(INCLUDES) tests/world_audio_test.hln
	$(HLC) test $(INCLUDES) tests/render_test.hln
	$(HLC) test $(INCLUDES) tests/integration_test.hln
	$(HLC) test $(INCLUDES) tests/procgen_test.hln

install: build
	sh scripts/install.sh --local --prefix "$(PREFIX)"

install-user: build
	sh scripts/install.sh --local --user

clean:
	rm -rf build
