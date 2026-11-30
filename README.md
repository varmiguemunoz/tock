<div align="center">

<img src="assets/pet.png" width="560" alt="Tock sprite sheet: a little orange robot idling, walking, typing, celebrating and sleeping" />

# tock

**A tiny pixel-art robot that lives on your Mac and keeps you focused.**

No dashboards. No notifications screaming at you. Just a small orange friend sitting on your desktop
who works when you work, throws a party when you finish, and takes a nap when you need a break.

</div>

---

## Why tock?

Most Pomodoro apps feel like spreadsheets with a timer glued on. tock feels like a 90s handheld game
that wandered onto your desktop and decided to stay.

- 🟧 **A real desktop pet.** Floats above every window, no borders, no background, no dock icon.
- 🖱️ **Drag it anywhere.** Corners, next to your editor, on top of your notes. It remembers where you left it.
- ⏱️ **Focus sessions of 5, 10 or 30 minutes.** One click on the robot opens a little game-style dialog.
- 💻 **It works with you.** While you focus, it types away on its own tiny laptop.
- 🎉 **It celebrates.** Finish a session and it jumps for joy.
- 😴 **Then it makes you rest.** Five minutes of mandatory nap time. No skipping, champ.
- 🌙 **It gets sleepy.** Ignore it for a while and it dozes off on its pillow.
- 🔈 **Tiny 8-bit chimes.** Soft blips when you start, pause, resume and finish. One click mutes them.
- 🪶 **Featherweight.** Plain C and Objective-C, no Electron, no dependencies. The whole app is ~110 KB.

## Quick start

You need a Mac running **macOS 11 or newer** and Apple's command line tools (they bring `clang` and `make`).

```bash
xcode-select --install          # skip if you already have them
git clone <repo-url> tock
cd tock
make run
```

That's it. Look at the bottom right corner of your screen. Say hi. 👋

Other handy commands:

| Command      | What it does                              |
| ------------ | ----------------------------------------- |
| `make`       | Builds `build/tock.app`                   |
| `make run`   | Builds, closes any running tock, launches |
| `make clean` | Deletes the build folder                  |
| `make dist`  | Builds a signed, notarized DMG ([see below](#shipping-it)) |

Want it forever? Drag `build/tock.app` into `/Applications` and add it to
**System Settings → General → Login Items**.

## How to play

| You do                       | tock does                                      |
| ---------------------------- | ---------------------------------------------- |
| Click the robot              | Opens (or closes) the focus dialog             |
| Drag the robot               | Wiggles while you carry it, then stays put     |
| Pick `5M`, `10M` or `30M`    | Remembers your favorite length                 |
| Press `START` or `Return`    | Starts focusing, a countdown appears below it  |
| Press `PAUSE` / `RESUME`     | Freezes the clock (and the robot)              |
| Press `RESET`                | Cancels the current focus session              |
| Click the speaker icon       | Mutes or unmutes the chimes                    |
| Press `Esc` or click outside | Closes the dialog                              |
| Press `QUIT`                 | Says goodbye                                   |

### The life of a session

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Working: START
    Working --> Working: PAUSE / RESUME
    Working --> Idle: RESET
    Working --> Celebrate: timer hits zero
    Celebrate --> Resting: after 2.4 s
    Resting --> Ready: after 5 min
    Ready --> Working: START
```

While resting you can't start a new session. That's the point. Go drink water. 💧

## How it's built

tock is split so the brain knows nothing about macOS, and macOS knows nothing about Pomodoro rules.

```
tock/
├── include/                 headers, mirrored by src/
├── src/
│   ├── core/                pure C: the Pomodoro state machine and a monotonic clock
│   ├── render/              pure C: animation clips and sprite sheet math
│   └── platform/macos/      Objective-C: windows, drawing, mouse, the dialog
├── assets/                  sprite sheet, chimes, app icon, Departure Mono font (copied into the app)
├── tools/pixelize.py        turns any sprite sheet drawing into a tock-ready sheet
├── Info.plist
└── Makefile
```

### The brain (`src/core`)

`state.c` is a small state machine: **idle → working → celebrate → resting → ready**.
It stores deadlines using a monotonic clock, so changing your system time or putting the Mac to sleep
can't cheat the timer. Pausing just freezes the remaining seconds.

### The animator (`src/render`)

`anim.c` defines one **clip** per mood: a list of frames, a speed, and the frame to loop back to.
That last bit lets the sleep clip play "lying down" once and then loop only the snoring part.
`anim_visual_for()` picks the right mood from the current state, whether you're dragging the robot,
and how long it's been since you touched it.

### The body (`src/platform/macos`)

- **`PetWindow` / `PetView`**: a borderless, transparent, always-on-top window. The sprite sheet is sliced
  once into frames at launch and drawn with nearest-neighbor scaling, so every pixel stays crisp at 2×.
- **`PopupMenu`**: a non-activating panel, so opening it never steals focus from the app you're working in.
  It's drawn like an RPG dialog box, tail pointing at the robot.
- **`PixelUI`**: the tiny design system. Palette, pixel font, chunky buttons, segmented progress bar.
- **`AppDelegate`**: glues it all together. There's a single timer, and it ticks at the current animation's
  speed (1 to 10 times per second). When tock is chilling, your CPU barely notices it exists.

## Make it yours

| Want to change…           | Look here                                              |
| ------------------------- | ------------------------------------------------------ |
| Rest length               | `REST_SECONDS` in `include/core/state.h`               |
| Celebration length        | `CELEBRATE_SECONDS` in `include/core/state.h`          |
| Session options           | `addDurationButtonsAtY:` in `PopupMenu.m`              |
| Robot size on screen      | `PET_SCALE` in `include/render/sprite.h`               |
| Animations and speeds     | the clip table in `src/render/anim.c`                  |
| Minutes before it naps    | `DROWSY_AFTER_SECONDS` in `src/render/anim.c`          |
| Colors                    | `PixelTone` in `include/platform/PixelUI.h`            |
| Chime volume              | `SOUND_VOLUME` in `src/platform/macos/AppDelegate.m`   |
| The chimes themselves     | swap `start`, `pause`, `resume`, `finish` `.wav` in `assets/` |

### The sprite sheet

`assets/pet.png` is 8 columns × 5 rows, each frame 56×44 pixels:

| Row | Mood                            |
| --- | ------------------------------- |
| 0   | Idle (breathing, blinking)      |
| 1   | Walking (used while dragging)   |
| 2   | Typing on the laptop            |
| 3   | Celebrating                     |
| 4   | Falling asleep, then snoring    |

### Draw your own robot

`tools/pixelize.py` turns a sprite sheet drawing (hand-made, exported from Aseprite, or AI-generated)
into a sheet tock can use right away. It works with any background color, strips it, snaps the art to a
real pixel grid, reduces it to a small palette, turns the ground shadow translucent and lines every frame
up by its feet so nothing jitters.

```bash
pip install pillow numpy scipy
python3 tools/pixelize.py my-robot.png assets/pet.png --preview preview.png
make run
```

The only rule: your drawing needs the **same 8 × 5 layout** as the table above, one mood per row.
Every frame always comes out at 56×44, so the app doesn't need to change.

| Option            | Default | What it does                                                    |
| ----------------- | ------- | --------------------------------------------------------------- |
| `--preview PATH`  | none    | Saves a 4× preview on a dark background                         |
| `--cols`/`--rows` | 8 / 5   | Frames per row and rows in your drawing                         |
| `--pixel-size N`  | auto    | Source pixels per art pixel. Auto makes the robot fill the frame |
| `--colors N`      | 10      | Palette size. Raise it if a small detail loses its color         |
| `--no-shadow`     | off     | Keep the ground color solid instead of a translucent shadow     |

## Shipping it

`make dist` builds a universal binary (Apple Silicon + Intel), signs it with your Developer ID using the
hardened runtime, wraps it in a DMG with an Applications shortcut, notarizes it with Apple and staples the
ticket. The result lands in `build/Tock-<version>.dmg`, ready to hand to anyone.

One-time setup (you need a paid Apple Developer account and a **Developer ID Application** certificate
in your keychain):

```bash
security find-identity -v -p codesigning          # copy your "Developer ID Application: ..." name
xcrun notarytool store-credentials tock-notary \
  --apple-id you@example.com --team-id ABCDE12345  # asks for an app-specific password
```

Then, every release:

```bash
# bump CFBundleShortVersionString and CFBundleVersion in Info.plist first
make dist SIGN_IDENTITY="Developer ID Application: Your Name (ABCDE12345)"
```

`SIGN_IDENTITY` defaults to `Developer ID Application` (fine if you only have one) and `NOTARY_PROFILE`
defaults to `tock-notary`. Smaller steps are there too: `make sign`, `make dmg`, `make notarize`.

## Credits

- Chimes: generated from scratch as little triangle-wave melodies, NES style.
- Pixel font: [Departure Mono](https://departuremono.com) by Helena Zhang, under the SIL Open Font License
  (see `assets/DepartureMono-OFL.txt`).
- Robot, code and questionable life choices: tock.

<div align="center">

**Now close this README and go focus. Your robot is waiting.** 🟧

</div>
