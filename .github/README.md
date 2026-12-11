<p align="center">
  <img src="../ios/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="OpenRCT2 Touch app icon" width="180">
</p>

<h1 align="center">OpenRCT2 Touch</h1>

<p align="center">
  <strong>OpenRCT2, running natively on iPad with touch-first controls.</strong><br>
  A community iPadOS port built for user-owned RCT2 data, hardware pointers,
  fingers, keyboards, mice, and trackpads.
</p>

<p align="center">
  <a href="licence.txt"><img alt="GPL-3.0-or-later" src="https://img.shields.io/badge/license-GPL--3.0--or--later-4b7b4b?style=flat-square"></a>
  <img alt="iPadOS 27" src="https://img.shields.io/badge/iPadOS-27-1f6f78?style=flat-square">
  <img alt="Native arm64" src="https://img.shields.io/badge/runtime-native%20arm64-d0953d?style=flat-square">
  <img alt="Physical device tested" src="https://img.shields.io/badge/device-M2%20iPad%20tested-4b7b4b?style=flat-square">
</p>

<p align="center">
  <a href="#what-works-today">Status</a> ·
  <a href="#install-on-an-ipad">Install</a> ·
  <a href="#touch-controls">Controls</a> ·
  <a href="#bring-your-own-game-data">Game data</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="docs/DEVELOPMENT-STATUS.md">Engineering log</a>
</p>

> [!IMPORTANT]
> **OpenRCT2 Touch does not include RollerCoaster Tycoon or RollerCoaster
> Tycoon 2.** You provide data from your own legally owned copy. Proprietary
> game content is never tracked in this repository or placed in a distributable
> application bundle.

## What is OpenRCT2 Touch?

OpenRCT2 Touch is an unofficial iPadOS fork of the open-source
[OpenRCT2](https://github.com/OpenRCT2/OpenRCT2) engine. It runs as a real
ARM64 application on iPad—there is no Windows executable, x86 emulation,
virtual machine, or game streaming involved. The engine's software framebuffer
is presented through SDL's Metal renderer, while iPad-specific input translates
finger gestures into OpenRCT2's established construction and pointer actions.

The goal is a playable iPad experience that preserves OpenRCT2's scenarios,
parks, construction tools, and modern quality-of-life improvements. This
repository is currently a **developer preview**. Signed development builds run
on physical iPhone and iPad hardware, and a private TestFlight beta is available
to configured testers. There is no public IPA or App Store release.

Branches: **`develop`** is a pure mirror of upstream OpenRCT2 and the GitHub
default branch. **`research/iphone`** holds the iPhone and iPad port (portrait,
Liquid Glass park chrome, iPhone Duo). **`research/mac-liquid-glass`** builds on
`research/iphone` and adds the native macOS Liquid Glass interface. Upstream
updates flow one way, `develop` → `research/iphone` → `research/mac-liquid-glass`,
by merge; see [`docs/touch/UPSTREAM-SYNC.md`](../docs/touch/UPSTREAM-SYNC.md).

The SwiftUI Liquid Glass park HUD and Duo-aware chrome are **fork product UX**,
not a proposed OpenRCT2 upstream UI. Do not open Touch / iPad chrome pull
requests against upstream without prior coordination (see
[`CONTRIBUTING.md`](CONTRIBUTING.md)).

## What works today

| Area | State | Current evidence |
| --- | :---: | --- |
| Native iOS runtime | ✅ | Signed ARM64 iPadOS app with SDL Metal presentation; universal portrait/landscape canvas, fluid system resizing, and standard status/Home UI are the live contract |
| User data and persistence | ✅ | User-owned RCT2 data in the app sandbox survives build replacement and relaunch; scenarios load on device |
| ZIP and folder import | ✅ | The first-run Liquid Glass panel accepts a dropped ZIP or a ZIP/folder chosen from Files; standard RCT2 data persists after relaunch and loads scenarios, and RCT Classic is also supported |
| Keyboard and trackpad | ✅ | Pointer controls, shortcuts, text entry, scrolling, and tuned viewport zoom work on device |
| Finger controls | ✅ | Placement, path painting/removal, pan, pinch zoom, construction rotation, and native text entry accepted on device |
| Apple Pencil | — | Not supported; the current gesture model requires fingers or a hardware pointer |
| Multiplayer | — | Networking is disabled in the current iPadOS build |
| Performance and stability | 🧪 | Current play is stable; formal 30 fps and 30-minute stress proofs remain |
| Plugins/custom scenarios | 🧭 | On-device content proof and final packaging audit remain |

The verified checkpoint and remaining acceptance gates are kept in
[`docs/DEVELOPMENT-STATUS.md`](../docs/DEVELOPMENT-STATUS.md) and
[`GOAL-LOOP.md`](../GOAL-LOOP.md).

TestFlight build 5 (`0.1.0`) is a ROM-free private beta with ZIP/folder import
for user-owned game data. Build 3 is also signed and installed on an iPad Pro
(12.9-inch, 6th generation) running iPadOS 26.5.2 under the previous development
bundle identifier. The current release line uses
`com.cjgaspari.openrct2touch`. A clean install
imports user-owned standard RCT2 data through Files, retains it after a forced
relaunch, and loads a scenario successfully.

## Touch controls

OpenRCT2 Touch keeps attached mouse, trackpad, and keyboard behavior intact.
Finger controls add the smallest gesture set needed to make construction
practical on glass.

| Gesture | Action |
| --- | --- |
| One-finger tap | Primary click and ordinary UI interaction |
| One-finger move during placement | Position the construction preview |
| Double tap during placement | Confirm placement |
| One-finger hold, then drag | Paint paths, terrain, water, or clear scenery |
| Two-finger drag | Pan the park at a controlled speed |
| Two-finger pinch | Zoom the park |
| Two-finger twist during placement | Rotate supported rides, scenery, and track designs |
| Two-finger tap on a path | Remove one path segment |
| Two-finger hold on a path, then drag | Remove path segments continuously |
| Long press outside paint tools | Secondary-click action |

The thresholds, gesture arbitration, rationale, and dated decision log live in
[`docs/TOUCH-CONTROLS.md`](../docs/TOUCH-CONTROLS.md).

Apple Pencil is not currently supported. It cannot reproduce the multi-finger
pan, pinch, twist, or secondary-action gestures used by this build. Use fingers
or an attached mouse/trackpad instead.

## Bring your own game data

Like upstream OpenRCT2, this project is an engine and requires original data
from **RollerCoaster Tycoon 2** or **RollerCoaster Tycoon Classic** that you own.
The standard RCT2 `Data/g1.dat` layout and RCT Classic `Assets/g1.dat` layout
are supported by the import flow. Put the complete, unmodified installation in
a ZIP, or copy the installation folder to iCloud Drive, **On My iPad**, or an
attached drive before first launch. The ZIP may contain the installation
directly or inside one enclosing folder. When importing a folder, select the
folder containing `Data`, not `Data` itself.

Standard RCT2:

```text
RollerCoaster Tycoon 2/
├── Data/
│   └── g1.dat
├── ObjData/
├── Scenarios/
└── Tracks/
```

RCT Classic:

```text
RollerCoaster Tycoon Classic/
└── Assets/
    └── g1.dat
```

If the folder exists only on your Mac, install OpenRCT2 Touch first, connect the
iPad by USB, select it in Finder, open the **Files** tab, and drag the complete
installation folder into **OpenRCT2 Touch**. In the app's picker, choose
**On My iPad → OpenRCT2 Touch → your installation folder**. The app copies the
validated data into its private `Documents/rct2` directory; after a successful
launch, the staging folder you dragged into Files can be removed to reclaim
space.

```text
Your legally owned RCT2 or RCT Classic folder
                       │
                       ▼  choose through iPadOS Files
          private application Documents storage
                       │
                       ▼
          native OpenRCT2 engine on your iPad
```

Repository safety checks reject game data in tracked files and audit every iOS
bundle before packaging or installation. Only the explanatory
[`ref/README.md`](../ref/README.md) may be tracked beneath `ref/`.

## Install on an iPad

There is no downloadable public build yet. The supported installation method
for this developer preview is to build from source on a Mac and sign the app
for an iPad registered to your Apple development team.

### Requirements

- An Apple Silicon Mac.
- Full Xcode with an iOS SDK and command-line tools installed.
- CMake 3.24 or newer, Ninja, pkg-config, and Git.
- An iPad running iPadOS 15 or newer, connected by USB, unlocked, trusted, and
  with Developer Mode enabled.
- An Apple ID selected as a development team in Xcode. Free Personal Team
  builds expire after seven days and must be rebuilt and reinstalled.
- User-owned RCT2 or RCT Classic data placed somewhere accessible in Files.

### 1. Clone and check the toolchain

```sh
git clone https://github.com/cjgaspari/OpenRCT2-iOS.git
cd OpenRCT2Touch
git switch research/iphone

./scripts/bootstrap.sh --install
```

`bootstrap.sh` does not require game data for an iOS-only build. Continue
directly to step 2 if you only want to install the iPad app.

The following macOS/headless test is optional and is not part of the iPad
build. Run it only if you have a local RCT2 installation, then point
`RCT2_DATA` at the folder that contains `Data/g1.dat`:

```sh
RCT2_DATA="/absolute/path/to/RollerCoaster Tycoon 2" \
    ./scripts/bootstrap.sh --require-data
./scripts/build-macos.sh
RCT2_DATA="/absolute/path/to/RollerCoaster Tycoon 2" \
    ./scripts/run-macos-headless.sh
```

### 2. Build the pinned iOS dependencies

The first dependency build downloads and compiles the pinned open-source
dependency set and can take a while. Generated files remain ignored under
`vendor/` and `build/`.

```sh
./scripts/build-ios-deps.sh device
```

For an optional Simulator build, use:

```sh
./scripts/build-ios-deps.sh sim
./scripts/build-ios.sh sim
./scripts/run-ios-sim.sh verify
```

For a one-click play session (opens Simulator, installs, launches):

```sh
./scripts/play-ios-sim.sh          # iPhone, reuse the last build
./scripts/play-ios-sim.sh ipad --rebuild
```

`run-ios-sim.sh` copies ignored `ref/rct2` into the local Simulator `.app` when
that folder exists, so the title screen can load without the Files picker. That
payload stays out of git, IPAs, and xcarchives.

### Optional: create a local unsigned IPA

After building the device app, this command creates an audited, ROM-free IPA
under `build/packages/`:

```sh
./scripts/build-ios.sh device
./scripts/package-ios-ipa.sh
```

The resulting IPA contains no RCT/RCT2 game data, code signature, or
provisioning profile. It is a local build artifact for advanced signing and
packaging workflows, not a generally installable public release. Ordinary
users should continue with the signed source-build instructions below.

### 3. Find the connected device and select a team

List the iPad identifier:

```sh
xcrun devicectl list devices
```

List local code-signing identities with:

```sh
security find-identity -v -p codesigning
```

For an Apple Development identity, the value in parentheses at the end of the
identity name is the team identifier. You can also confirm the account and team
under **Xcode → Settings → Accounts**. Team and device identifiers are passed
only as environment variables; the scripts never save them in the repository.

### 4. Sign, install, and launch

For a short step-by-step guide (iPhone, iPad, or both), see
[`docs/BUILD-AND-RUN.md`](../docs/BUILD-AND-RUN.md).

One-time local setup (team and device identifiers stay out of git):

```sh
mkdir -p runtime
cp scripts/device.env.example runtime/device.env
# Set OPENRCT2_DEVELOPMENT_TEAM in runtime/device.env
```

Then:

```sh
./scripts/play-ios-device.sh           # prefers iPhone Duo
./scripts/play-ios-device.sh --duo     # requires iPhone Duo
./scripts/play-ios-device.sh --ipad    # prefers iPad Pro
./scripts/play-ios-device.sh --all     # every connected device
```

That signs a device build, copies ignored `ref/rct2` into the `.app` before
codesign, installs it on the connected iPhone or iPad, and launches. You can
still pass identifiers as environment variables instead of `runtime/device.env`.
Or run the two-step form:

```sh
OPENRCT2_DEVELOPMENT_TEAM=<team-identifier> \
OPENRCT2_DEVICE_UDID=<device-identifier> \
    ./scripts/build-ios-device.sh signed

OPENRCT2_DEVICE_UDID=<device-identifier> \
    ./scripts/install-run-ios.sh
```

The device build automatically creates the required redistributable OpenRCT2
engine assets, including `g2.dat`. These are mandatory app components, but they
are separate from user-owned RCT2 game data. Proprietary RCT2 data is not
needed until the first-launch Files import.

The install script reruns the repository and bundle audits before installing.
The bundle contains the OpenRCT2 engine, required open-source notices, and no
proprietary RCT2 data. It also saves the device launch console to
`runtime/device-logs/OpenRCT2Touch-launch.log`.

### 5. Import your game data

1. Launch OpenRCT2 Touch and tap **OK** on the missing-data explanation.
2. In the Liquid Glass import panel, drop your ZIP, tap **Choose ZIP**, or tap
   **Choose Folder**. Select the data described in
   [Bring your own game data](#bring-your-own-game-data).
3. Leave the app open while it safely extracts (when needed), validates, and
   copies the data into its private Documents container.
4. Load a scenario, quit the app, reopen it, and confirm the scenario remains
   available.

If validation fails, check that the selected folder or ZIP contains an
installation root with `Data/g1.dat` or `Assets/g1.dat`. Rebuilding with the same bundle
identifier preserves the sandbox. Any bundle-identifier change creates a new
sandbox. The current `com.cjgaspari.openrct2touch` release therefore requires
existing development testers to import once after updating.

### Troubleshooting

- **No device appears:** unlock the iPad, accept the trust prompt, reconnect
  USB, and rerun `xcrun devicectl list devices`.
- **Developer Mode is required:** enable it under **Settings → Privacy &
  Security → Developer Mode**, restart the iPad, and confirm the prompt.
- **Signing fails:** open Xcode, sign into the intended Apple ID, and verify the
  team can register the connected device.
- **The app stopped launching after several days:** rebuild and reinstall; free
  Personal Team provisioning is temporary.
- **The software keyboard stays hidden:** disconnect or disable the attached
  hardware keyboard. iPadOS intentionally suppresses the software keyboard
  while a hardware keyboard is active.
- **The import panel does not appear:** make sure OpenRCT2 Touch is active,
  dismiss any software keyboard, and retry. If it still fails, capture the
  device log and file an iPad-port issue.
- **The app closes immediately:** rerun `./scripts/install-run-ios.sh` to save
  the launch console, reproduce the crash, wait a few seconds, and collect the
  iPad crash report with:

  ```sh
  OPENRCT2_DEVICE_UDID=<device-identifier> ./scripts/collect-crash.sh
  ```

  Attach the console log and the newest file from `runtime/device-crashes/` to
  an iPad-port issue. A crash on a beta iPadOS release cannot be diagnosed from
  the icon disappearing alone.
- **Two OpenRCT2 Touch icons appear after updating:** builds using a former
  bundle identifier can coexist with the current `com.cjgaspari.openrct2touch`
  app. Do not delete an older app until you have accounted for any saves in
  its separate sandbox.

## Known limitations

- Apple Pencil and multiplayer are unsupported.
- Plugin and custom-scenario loading have not yet been proven on device.
- The formal 30 fps benchmark and 30-minute stress test remain outstanding.
- This project currently provides source and development signing workflows,
  not a generally installable IPA or TestFlight build.

See [`docs/RELEASE-CHECKLIST.md`](../docs/RELEASE-CHECKLIST.md) for the exact source
preview and binary-release gates.

## FAQ

### Why is there no public IPA?

OpenRCT2 Touch can already produce an audited, unsigned `.ipa` locally. We have
not published it as a general download because creating the file and releasing a
legally compliant, installable binary are different things:

- **The app must not contain RollerCoaster Tycoon data.** OpenRCT2 needs graphics,
  sounds, models, and other files from RCT2 or RCT Classic. Those files are
  proprietary, so every user must import data from a copy they legally own.
- **The OpenRCT2 code is GPLv3-or-later.** Any binary release must preserve the
  licence and attribution, keep the Touch modifications under the GPL, and give
  recipients access to the exact corresponding source without adding
  incompatible restrictions.
- **iPad apps require an Apple signing and distribution arrangement.** An
  unsigned IPA from GitHub is not directly installable on an ordinary iPad.
  Registered-device distribution, TestFlight, the App Store, and eligible
  alternative distribution each have different provisioning and contract terms.
  The interaction between those terms and GPLv3 needs project-specific review
  before we choose a public binary channel.
- **The binary-release proof is not finished.** The complete pointer and
  finger-only playthroughs, performance and stress tests, plugin or custom-content
  proof, package audit, and second-device installation are still release gates.

For now, publishing source and letting users build and sign their own copy is the
clearest compliant path. This is not a claim that GPL software cannot run on
iPadOS, or that OpenRCT2 Touch can never have a binary release. A binary beta can
follow once the remaining checks pass and a suitable distribution channel has
been selected and reviewed. See the
[`release checklist`](../docs/RELEASE-CHECKLIST.md) for the exact gates. This is a
project policy summary, not legal advice.

## Project boundary and credits

OpenRCT2 Touch is an independent, human-directed community port. It is not
affiliated with or endorsed by the OpenRCT2 team, Chris Sawyer, Atari, or the
owners of the RollerCoaster Tycoon trademarks. Report iPad-port issues in this
fork's [issue tracker](https://github.com/cjgaspari/OpenRCT2-iOS/issues),
not to upstream OpenRCT2.

The port exists because of the years of work by the
[OpenRCT2 developers and contributors](../contributors.md). Their copyright
notices, project history, contribution material, and GPLv3-or-later licence are
preserved. New port code is distributed under the same licence; see
[`licence.txt`](../licence.txt), [`NOTICE.md`](../NOTICE.md), and
[`CONTRIBUTING.md`](CONTRIBUTING.md).

---

---

## Upstream OpenRCT2 project information

The root [`readme.md`](../readme.md) is upstream OpenRCT2's README, kept
byte-identical so upstream syncs never conflict. Its downloads, community
links, supported desktop platforms, and contribution instructions describe the
upstream project, not a downloadable OpenRCT2 Touch release.
