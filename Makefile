CC = clang
ARCHS = -arch arm64 -arch x86_64
CFLAGS = -Wall -Wextra -O2 -Iinclude -fobjc-arc -mmacosx-version-min=11.0 $(ARCHS)
FRAMEWORKS = -framework Cocoa -framework QuartzCore -framework ImageIO
SOURCES = $(wildcard src/core/*.c src/render/*.c src/platform/macos/*.m)
HEADERS = $(wildcard include/*/*.h)
APP = build/tock.app
BIN = $(APP)/Contents/MacOS/tock

VERSION = $(shell /usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)
DMG = build/Tock-$(VERSION).dmg
SIGN_IDENTITY ?= Developer ID Application
NOTARY_PROFILE ?= tock-notary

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

sign: all
	codesign --force --options runtime --timestamp --sign "$(SIGN_IDENTITY)" $(APP)
	codesign --verify --strict --verbose=2 $(APP)

dmg: sign
	rm -rf build/dmg $(DMG)
	mkdir -p build/dmg
	cp -R $(APP) build/dmg/
	ln -s /Applications build/dmg/Applications
	hdiutil create -volname "Tock" -srcfolder build/dmg -ov -format UDZO $(DMG)
	codesign --force --timestamp --sign "$(SIGN_IDENTITY)" $(DMG)

notarize: dmg
	xcrun notarytool submit $(DMG) --keychain-profile "$(NOTARY_PROFILE)" --wait
	xcrun stapler staple $(DMG)
	spctl --assess --type open --context context:primary-signature --verbose $(DMG)

dist: clean
	$(MAKE) notarize

clean:
	rm -rf build

.PHONY: all resources run sign dmg notarize dist clean
