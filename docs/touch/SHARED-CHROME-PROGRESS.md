# Shared chrome progress (`research/shared-chrome`)

Branch: `research/shared-chrome`, created from `research/mac-liquid-glass` at 66366f82c1.
Plan: the 7-step "Liquid Glass, iPhone Duo and shared chrome research" doc
(shared action core, Mac on the router, ChromeKit, shared browsers, iPhone
ChromeRegion layout, Mac SwiftUI glass toolbar, Duo inner display).

Resume rule: pick the first step that is not `merged`, read its notes, and
continue on its short-lived branch (or recreate it from
`research/shared-chrome`). Every merged step is pushed.

Verification for every step:

- `./scripts/run-macos-headless.sh` (checksum unchanged)
- `./scripts/build-ios.sh sim` and `./scripts/run-ios-sim.sh verify all`
  (iPhone Duo + iPad)
- Mac Glass app launch (`SKIP_BUILD=1 ./scripts/run-macos.sh`, chrome
  attached, no errors)

| Step | Track | Branch | Status | Merge commit | Verification | Needs CJ |
| --- | --- | --- | --- | --- | --- | --- |
| 1. Shared action core (C++), iOS on it | A | `touch/chrome-core` | in progress | | | |
| 2. Mac on the router, drop WIDX/DDIDX replay | A | `touch/mac-router` | not started | | | |
| 3. ChromeKit models, menu catalog, glass tokens, bridge set | B | `touch/chromekit` | ready for merge (bridge rename left to Track A) | | | |
| 4. Shared scenario picker + load/save views | B | `touch/shared-browsers` | not started | | | |
| 5. iPhone ParkChromeRootView + ChromeRegion layout | - | `touch/iphone-chrome-region` | not started | | | |
| 6. Mac toolbar to SwiftUI glass, labs to debug menu | - | `touch/mac-swiftui-toolbar` | not started | | | |
| 7. Duo inner display via hinge | - | `touch/duo-inner-display` | not started | | | |

## Notes

### Step 3 (Track B) — ChromeKit models, menu catalog, glass tokens

Branch `touch/chromekit`. New fork-owned folder `shared/ChromeKit/`, listed in
both `ios/cmake/UiSources.cmake` (module `OpenRCT2TouchChrome`) and
`macos/cmake/UiSources.cmake` (module `OpenRCT2MacChrome`).

- Moved from `ios/platform/chrome` (git renames): `ChromeAction.swift` (was
  `ParkChromeActions.swift`; enum `ParkChromeAction` -> `ChromeAction`,
  `ParkChromeViewportFlag` -> `ChromeViewportFlag`, raw values unchanged ==
  `kNativeChrome*`), `ChromeMenuCatalog.swift` (was `ParkMenuCatalog.swift`;
  `ParkMenuItem` -> `ChromeMenuItem`), `ParkChromeModel.swift`,
  `ScenarioPickerModel.swift`, `LoadSaveModel.swift`.
- `ParkChromeModel` now also holds `isMuted`, `temperature`, `weather`; the
  touch-only layout prefs (swap bottom controls, Duo right chrome) sit behind
  `#if os(iOS)`. The Mac `MacParkChromeModel` keeps its toast/icon/title
  state but its status/pause/mute/speed are now forwarding properties over a
  shared `park: ParkChromeModel` (no behaviour change; bridges unchanged).
- Menu catalog: `ChromeMenuItem` (id, title, subtitle, SF Symbols,
  `ChromeAction`) plus `playback`/`camera` groups, `sections`,
  `item(id:)`, Mac menu bar key equivalents (`shortcut`) and a transitional
  `macLegacy` WIDX/DDIDX pair per entry. `ChromeMenuRow`, `ChromeMenuLabel`,
  `ChromeSymbol` (was `MenuRow`/`ParkMenuLabel`/`ParkChromeSymbol`) moved to
  `ChromeMenuViews.swift`.
- Glass tokens: `ChromeGlassTokens.standard` = locked Mac Style Lab defaults
  (regular glass, 18 pt glass corners, 20 pt plate corners, 0.15 dimming, no
  panel tint, orange primary-action tint only, 44 pt minimum target, 8 pt
  cluster spacing). Read via `@Environment(\.chromeGlass)`, which turns off
  the custom opacity boosts (dimming, frost, clear glass, translucent labels)
  under Reduce Transparency or Increase Contrast. iOS `ViewRotateCluster`,
  `BuildCluster`, status/pause capsule padding, and the Mac Style Lab knob
  defaults/Reset and `MacGlassTextPlate` read the tokens. `GlassIconButton`
  and `ChromeGlassCluster` (unused on iOS today) moved to ChromeKit
  `ChromeGlassControls.swift`.
- Net (step 3 code commit): 745 insertions, 352 deletions across 15 files;
  iOS `GlassChrome.swift` shrank by ~220 lines (controls and menu views moved
  to ChromeKit), the Mac model dropped its parallel `@Published` park state.
  Most added lines are the Mac adoption tables (shortcuts, legacy commands)
  and token docs.
- Verification: `run-macos-headless.sh` checksum
  25232284e49cf2cb000000000000000000000000; `build-ios.sh sim` "iOS app bundle
  passed". Simulator and Mac Glass launch not run (lead runs after merge).

Still needed from Track A (step 2): the Mac toolbar menus
(`MacToolbarMenus.swift`) and menu bar (`MacMenuBar.swift`) still build their
own NSMenus and send TopToolbar WIDX/DDIDX codes. Once the Mac routes
`ChromeAction` codes, rebuild those menus from `ChromeMenuCatalog.sections`
and delete `ChromeMenuItem.macLegacy` / `macLegacyCommands`. Mac-only commands
with no `ChromeAction` code yet (mute, rotate anticlockwise, transparent
water, remove base land/vertical faces, see-through vehicles/vegetation/paths/
supports, the three separate height-mark toggles, screenshots, object
selection, inventions, scenario options, sandbox/clearance/support cheats,
console, debug paint, multiplayer, chat, close window(s), keyboard shortcuts,
new game, exit) need codes in the shared C++ `ChromeAction` enum first.
