CC = clang
CFLAGS = -Wall -Wextra -O2 -Iinclude -fobjc-arc
FRAMEWORKS = -framework Cocoa -framework QuartzCore -framework ImageIO
SOURCES = $(wildcard src/core/*.c src/render/*.c src/platform/macos/*.m)
HEADERS = $(wildcard include/*/*.h)
APP = build/tock.app
BIN = $(APP)/Contents/MacOS/tock

all: $(BIN) resources

$(BIN): $(SOURCES) $(HEADERS)
	mkdir -p $(dir $@)
	$(CC) $(CFLAGS) $(SOURCES) -o $@ $(FRAMEWORKS)

resources: Info.plist $(wildcard assets/*)
	mkdir -p $(APP)/Contents/Resources
	cp Info.plist $(APP)/Contents/
	cp assets/* $(APP)/Contents/Resources/

run: all
	pkill -x tock || true
	open $(APP)

clean:
	rm -rf build

.PHONY: all resources run clean
