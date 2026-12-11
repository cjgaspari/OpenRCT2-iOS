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
| 1. Shared action core (C++), iOS on it | A | `touch/chrome-core` | merged | see git log (`Merge touch/chrome-core`) | headless checksum unchanged; iOS sim build; sim verify iphone+ipad | none (no visible change) |
| 2. Mac on the router, drop WIDX/DDIDX replay | A | `touch/mac-router` | merged | `Merge touch/mac-router` | headless; Mac + iOS sim builds; Mac Glass launch (chrome attached) | click through every Mac toolbar pop-up and menu bar item | | | |
| 3. ChromeKit models, menu catalog, glass tokens, bridge set | B | `touch/chromekit` | merged (bridge rename left to step 2) | `Merge touch/chromekit` | headless; iOS sim build; sim verify iphone+ipad; Mac Glass launch (chrome attached) | glass look on iPhone/iPad/Mac |
| 4. Shared scenario picker + load/save views | B | `touch/chromekit` | merged | `Merge touch/chromekit` | as step 3 | picker + load/save sheets on Duo (portrait/landscape), iPad, Mac panels |
| 5. iPhone ParkChromeRootView + ChromeRegion layout | C | `touch/iphone-chrome-region` | merged | `Merge touch/iphone-chrome-region` | iOS sim build; headless; ChromeRegion self-check 169/169; sim verify iphone+ipad | Duo outer rail, Duo inner fold, iPad corners, pass-through, speed chip + Build tray morph feel |
| 6. Mac toolbar to SwiftUI glass, labs to debug menu | A | `touch/mac-swiftui-toolbar`, `touch/duo-inner-display` | merged | `Merge touch/mac-swiftui-toolbar`, `Merge touch/duo-inner-display` | Mac build; headless; Mac Glass launch | Develop menu shows only with Debugging tools on; Reduce Transparency look; toolbar groups look unchanged |
| 7. Duo inner display via hinge | A | `touch/duo-inner-display` | merged | `Merge touch/duo-inner-display` | iOS sim build; headless; ChromeRegion self-check 175/175; sim verify iphone+ipad | open the Duo: tool strip right of the fold, hides when closed, scrolls when narrow |

## Notes

### Steps 6 and 7 — shared toolbar group, Duo inner display

- Mac toolbar: already SwiftUI glass in an `NSHostingView` (NSGlassEffectView
  remains only for panels). Its group capsule is now ChromeKit
  `ChromeToolbarGroup` (GlassEffectContainer + union + plate), also used by the
  iPhone tool strip. Labs moved to a Develop menu (debugging tools only);
  HUD glass drops tint/dimming under Reduce Transparency / Increase Contrast.
- Duo inner display: `ParkChromePassThroughView` adds a `UIHingeInteraction`
  (iOS 27.1); `ChromeRegionInputs.hingeOpen` feeds the planner. With a fold
  and an open (or unknown) hinge, `ChromeRegionPlanner.innerToolbarFrame`
  gives the trailing pane between the fold and pause/speed, and the new
  `ChromeSlot.toolbar` holds `ChromeToolbarStrip` (Build, Park, Windows
  groups from `ChromeMenuCatalog`, scrolls when narrow). Closed hinge or no
  fold: no strip. SwiftUI `onHingeChange` exists too; the UIKit interaction
  was used because all layout inputs are read in the UIKit host.

### Step 2 (Track A) — Mac on the shared router

The Mac toolbar, toolbar pop-ups, menu bar, title buttons and news toast now
send shared `ChromeCommand`s (`ChromeAction` + extra). `MacChromeOnAction` is a
thin call to `RouteChromeAction` (`cancelToolBeforeSave`); the TopToolbar
WIDX/DDIDX enums, `HandleFileMenu`/`HandleViewMenu`/`HandleCheatsMenu` and the
10001-10022 codes are gone. `MacChromeMenus` (MacToolbarMenus.swift) holds the
File/Speed/View/Map/Cheats/Debug/Network rows once for both the pop-ups and the
menu bar. Checkmarks come from `ChromeViewToggleIsOn` via the C bridge
`OpenRCT2ChromeViewToggleIsOn`. The Mac HUD status reads
`Chrome::ReadParkState()`. `ChromeMenuItem.macLegacy` is deleted.
`MacToolbarWIDX` stays only as the toolbar button id (icon names, visibility
defaults), with `command` for plain clicks.

Bridge set: the platform session bridges (`OpenRCT2TouchChrome*`,
`OpenRCT2MacChrome*`) keep their names because their attach/host signatures
differ; the shared query bridge is `OpenRCT2ChromeViewToggleIsOn`. Folding
the status/state setters into one `OpenRCT2Chrome*` set is left for step 6,
when both toolbars share SwiftUI clusters.

### Step 1 (Track A) — shared C++ chrome core

`shared/chrome-core/`: `ChromeAction.h` (one vocabulary; codes 1-43 are the
old iOS `kNativeChrome*` values, 44-81 add the Mac file/view/debug/cheat/
title/toast commands), `ChromeActionRouter.{h,cpp}` (calls game/window APIs
directly; `centreOpenedWindows` for touch, `cancelToolBeforeSave` for Mac),
`ParkStateSnapshot.{h,cpp}` (park-open gate + status/state snapshot incl.
year, temperature, weather, mute, user pause), `ChromeSnapshots.{h,cpp}`
(scenario picker and load/save JSON). Compiled for iOS and Mac via
`cmake/touch/UiSources.cmake`; `${ROOT_DIR}/shared` is on the include path
(`cmake/touch/UiTarget.cmake`). iOS router/park-state files deleted; the
scenario picker and load/save `.mm` files keep only platform glue.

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

### Step 4 (Track B) — shared scenario picker and load/save browsers

Done on the same branch (`touch/chromekit`) right after step 3.

- New ChromeKit views, based on the Mac `MacTitleBrowsers.swift` design:
  `ScenarioPickerBrowser` (source selector — segmented when it fits, else a
  pull-down — scenario list with category headers, detail pane with preview,
  description/objective, and a pinned Start button) and `LoadSaveBrowser`
  (file list, name field when saving, footer with count, optional Refresh,
  Load/Save), plus `ChromeBrowserStyle.swift` (platform metrics, label
  colours, plate/list/row helpers). Lists and rows use plain backgrounds and
  the shared rounded selection fill; glass only on the footer/Start buttons.
  The Mac keeps its token text plate under lists (`#if os(macOS)`).
- iOS: `ScenarioPickerView.swift` and `LoadSaveView.swift` deleted; the
  inert sheet anchors (`ScenarioPickerRootView`, `LoadSaveRootView`) now live
  in `ParkChromeRootView.swift` and present the shared views as
  medium/large page sheets. Touch keeps 52 pt rows, Dynamic Type, large
  primary buttons, tap-to-load / tap-to-overwrite (no hover or double-click),
  and pushes the scenario detail as a page below 680 pt width (iPhone
  portrait). The JSON data path is unchanged: the models still decode the
  same `NativeScenarioPicker.iOS.mm` / `NativeLoadSave.iOS.mm` snapshots.
- Mac: also on the shared views, with no C++ change. `MacTitleBrowsers.swift`
  now adapts the pull-style C API into the shared models (scenario ids = row
  indices of the active tab, rebuilt on `scenarioSource`; file ids = save
  indices) and handles the model's `ChromeAction` codes in Swift. The Style
  Lab knobs reach the shared views through `MacGlassTokensScope`
  (`\.chromeGlassBase`). New on the Mac: an overwrite confirmation when saving
  over an existing park.
- Model additions: `present(snapshot:)`, `updateScenarios(_:)`,
  `updateFiles(_:)`, `onRefresh`/`refresh()`; `selectSource` queues before
  picking the preferred scenario so a host can load the source synchronously.
- Net (step 4 code commit): about -1149/+1012 lines (-137) across iOS, Mac,
  and ChromeKit.

Lead visual checks: scenario picker and load/save sheets on iPhone Duo
(portrait and landscape) and iPad (column layout); Mac Select Scenario, Load
Saved Game, and Save Game panels (layout, preview, Style Lab ⌥⌘G still live).

### Step 5 (Track C) — iPhone/iPad ChromeRegion layout

Branch `touch/iphone-chrome-region` from `research/shared-chrome`.

- One host: `ParkChromeSession` installs a single full-scene
  `ParkChromeHostingController<ParkChromeRootView>` inside
  `ParkChromePassThroughView` (before: four sized hosts for status, pause,
  View, Build plus two full-screen modal hosts). The View/Build tools
  sheets and the scenario picker and load/save sheet anchors now hang off
  that one root view. Hit testing passes a touch through unless it lands
  within 4 pt of a placed control frame (the layout reports the frames).
  The `attached SwiftUI park overlay` log line is unchanged (it lives in
  `NativeChromeOverlay.iOS.mm`).
- Placement: `ios/platform/chrome/ChromeRegionPlacement.swift` (CoreGraphics
  only) defines `ChromeRegion` (`topBar`, `bottomBar`, `trailingRail`,
  `innerDisplayToolbar`), `ChromeRegionInputs` and `ChromeRegionPlanner`
  (regions, axes, status width cap, slot frames, occlusion displacement).
  `ChromeRegionLayout` (a SwiftUI `Layout`, `ParkChromeLayout.swift`)
  measures the tagged controls and places them with the planner. The UIKit
  container reads its inputs in `layoutSubviews`: corner-adapted
  directional safe area, size classes, swap preference, the scene status
  bar frame (as an occlusion), and on iOS 27.1+ the vertical bar edge,
  the trailing bar layout region, and active occlusion/division reserved
  regions.
- Rules: status leading top; pause/speed trailing top; View/rotate on the
  leading thumb (stacked unless compact height); Build trailing. When the
  system puts vertical bars on the trailing edge, pause/speed moves to the
  top and Build to the bottom of a trailing rail (the system bar region,
  else the trailing safe-area strip if at least 44 pt wide, else a 44 pt
  column inside the safe area); status and View stay put. A vertical fold
  crossing the top bar makes it the `innerDisplayToolbar`: status is capped
  to the leading pane. Swap bottom controls still works off the rail.
- Removed: the hard-coded 64 pt rail, the manual Duo right-edge toggle
  (`usesDuoRightChrome`, `isDuoRightChromeActive`; the stored default is
  cleared once), `trailingControlRailTop`, `TopChromeBar`,
  `ParkChromeDockView`, `ParkChromeStatusView`, `ModalHostingController`.
- Glass: status, playback, View/rotate, speed chip, and tray buttons use
  `ChromeGlassTokens.controlGlass` (regular, interactive); only the Build
  hammer uses `primaryActionGlass` (orange, interactive). Every control is
  at least 44 pt. `GlassEffectContainer` + `glassEffectID`: a speed chip
  morphs out of the playback capsule while speed is above 1x (tap cycles
  2x, 3x, 4x, 1x); the hammer morphs into a tray of the seven build tools
  plus "All build tools" (opens the existing Build sheet). The tray stacks
  upward when it fits, else sideways toward the middle. The pause menu
  label now always shows play/pause (the speed lives on the chip).
- iOS 27.1 APIs (checked in the iPhoneSimulator 27.3 SDK swiftinterfaces):
  used `UITraitCollection.verticalBarEdge` +
  `systemTraitsAffectingVerticalBarEdge`, `UIView.layoutGuide(for:
  .bar(onEdge: NSDirectionalRectEdge, extent:))`, and
  `UIView.reservedRegions(kind: .occlusion / .division)`. Also present but
  not used: SwiftUI `\.toolbarVerticalEdge` and `GeometryProxy
  .reservedRegions` (the UIKit host already measures the same facts, and
  the bar region exists only in UIKit); `.bar(onEdge:)` without extent is
  iOS 27.2. Before 27.1 the layout falls back to the safe area only (no
  rail, no fold handling). Corner adaptation uses the iOS 26
  `directionalEdgeInsets(for: .safeArea(cornerAdaptation: .horizontal))`.
- Self-check: `ios/tests/ChromeRegionTests/run.sh` compiles the placement
  file with `main.swift` on the Mac host. Output:

  ```text
  PASS iPhone portrait
       axes view=vertical playback=horizontal tray=vertical
       status=topBar(12,74 322x44) playback=topBar(346,74 44x44) view=bottomBar(12,732 44x96) build=bottomBar(346,784 44x44)
  PASS iPhone landscape (compact height)
       axes view=horizontal playback=horizontal tray=horizontal
       status=topBar(74,12 360x44) playback=topBar(756,12 44x44) view=bottomBar(74,325 96x44) build=bottomBar(756,325 44x44)
  PASS iPad regular
       axes view=vertical playback=horizontal tray=vertical
       status=topBar(12,36 360x44) playback=topBar(976,36 44x44) view=bottomBar(12,1248 44x96) build=bottomBar(976,1300 44x44)
  PASS iPhone Duo outer (trailing bar edge)
       axes view=horizontal playback=vertical tray=horizontal
       status=topBar(32,12 360x44) playback=trailingRail(763,38 44x44) view=bottomBar(32,322 96x44) build=trailingRail(763,322 44x44)
  PASS iPhone Duo outer (27.1 bar region)
       axes view=horizontal playback=vertical tray=horizontal
       status=topBar(32,12 360x44) playback=trailingRail(766,38 44x44) view=bottomBar(32,322 96x44) build=trailingRail(766,322 44x44)
  PASS iPhone Duo inner (open)
       axes view=vertical playback=horizontal tray=vertical
       status=innerDisplayToolbar(12,42 360x44) playback=innerDisplayToolbar(944,42 44x44) view=bottomBar(12,772 44x96) build=bottomBar(944,824 44x44)
  169/169 checks passed
  ```

  Device geometries in the check are representative inputs, not measured
  hardware values.
- Verification: `build-ios.sh sim` "iOS app bundle passed";
  `run-macos-headless.sh` checksum 25232284e49cf2cb000000000000000000000000.
  Simulator and device runs left to the lead.

Lead/CJ checks: chrome placement on Duo outer portrait and landscape
(does the trailing rail appear only with a trailing bar edge, rail width
from the 60 pt bar extent, pause below the status bar), Duo inner open
(status stays left of the fold), iPad; pass-through (park pans and taps
right next to controls, Home and edge gestures win); speed chip and Build
tray morph feel; tray in compact-height landscape (sideways); sheets
(View, Build list, scenario picker, load/save) still present.


## Follow-up: Mac desktop chrome on large iOS screens (CJ, 2026-12-11)

CJ saw the step-7 tool strip only on a half-folded Duo and asked to remove
it, keep the simplified iPhone layout on the outer display, and show the
full Mac interface when the Duo is open, with a setting to always keep the
simplified layout. Branch `touch/duo-desktop-chrome`, merged here.

- Removed: the inner-display tool strip (`ChromeToolbarStrip`,
  `ChromeSlot.toolbar`, `innerToolbarFrame`) and the `UIHingeInteraction`.
- Shared ChromeKit: `DesktopChromeItems.swift` (toolbar items in classic
  TopToolbar order, pop-up menu rows, sprite store, plate tints) and
  `DesktopChromeViews.swift` (`DesktopToolbar` overflow groups,
  `DesktopToolGroup`, `DesktopToolbarButton`, status and date panels). The
  Mac HUD now hosts these; Mac menus use the shared rows (`MacMenuEntry`,
  `MacChromeMenus` are typealiases). The view-toggle C bridge and the
  weather label moved to `shared/chrome-core`.
- iOS: `ChromeRegionPlanner.interfaceMode` picks `.desktop` on a
  regular-by-regular screen with no active division (open Duo inner
  display, iPad) unless "Always use simplified iPhone layout" is on;
  everything else stays `.simplified`. Space decides, not the hinge.
  `DesktopParkChrome` shows the shared toolbar (SwiftUI menus, 52 pt
  buttons, overflow into "…"), clear of the status bar, and the
  status/date panels; hit frames pass every other touch to the park.
  Sheets live outside the mode switch, so they survive it.
- The setting: File menu (desktop) and View → Options (simplified),
  persisted as `openrct2.touch.alwaysSimplifiedLayout`, default off.
- iOS bundles the tracked g2 toolbar sprites (`ToolbarSprites/`); the
  bundle audit allows only exact copies of the tracked files.
- Verification: ChromeRegion 178/178 (mode selection added), Mac build,
  headless checksum 25232284e49cf2cb000000000000000000000000, Mac Glass
  launch, iOS Simulator build; iPhone Duo Simulator showed the simplified
  chrome closed and the desktop chrome open. Installed on CJ's iPhone Duo
  for the device check.

### Status pills (CJ, 2026-12-11)

Branch `touch/status-pills`. The bottom status squares of the Mac interface
(`DesktopStatusPanel`, `DesktopDateWeatherPanel`) are replaced by two pills
styled like the compact iPhone status bar.

- Shared ChromeKit file `ChromeStatusPill.swift` (listed in both
  `macos/cmake/UiSources.cmake` and `ios/cmake/UiSources.cmake`):
  `TabularStatusValue` and `ChromeStatusItem` (icon + tabular value) moved
  out of the iOS `GlassChrome.swift`; the compact status bar now uses them
  with the same icons, colors and prototypes, so its look is unchanged.
  `ChromeStatusPill` puts items in one capsule of `glass.controlGlass` with
  the token capsule padding and 44 pt minimum height, and reports its frame
  with `desktopHitFrame()`. `ChromeParkStatusPill` (bottom left: cash,
  guests, rating) and `ChromeDateWeatherPill` (bottom right: date,
  temperature, weather) are used by the Mac HUD and by `DesktopParkChrome`
  on iOS. Glass comes from the token environment, so the Mac Style Lab
  scope and Reduce Transparency apply.
- The old panels had no taps or menus; the pills have none either.
- The Mac status strings now carry bare guest and rating numbers (the
  icons label them), matching iOS. The Mac bottom row is 44 pt × chrome
  scale tall, pills aligned to its bottom.
- Verification: headless checksum 25232284e49cf2cb000000000000000000000000,
  `build-macos.sh` passed, `build-ios.sh device` "iOS app bundle passed".
  Mac Glass launch, Simulator and device checks left to the lead.

### Build tray scrolling and Default Build view

Branch `touch/build-tray-scroll` (CJ asks, 2026-12-11).

- Scrolling: `ChromeRegionPlanner.buildWidthLimit` caps the Build cluster
  at the room between the hammer and View/rotate on the bottom bar (inside
  the corner-adapted safe area; from the hammer column on the trailing
  rail). `place` clamps the Build slot to it, so the reported hit frame is
  the visible tray. A horizontal tray in `BuildCluster` is the same row
  (tray bubbles, a clear hammer slot, same spacing and glass IDs) inside a
  horizontal `ScrollView` anchored at the hammer end; the real hammer sits
  over the slot so it never scrolls away and the tray still morphs out of
  and back into it. Fits: no bounce, looks as before. The vertical tray is
  unchanged: the planner only picks it when the whole stack fits the
  height (top row cleared), so it cannot overflow.
- Self-check: open-tray cases added (portrait and iPad vertical and fitting;
  landscape, Duo outer, swapped fit; a 568x320 landscape and a 375x420
  window clamp and scroll).
- Default Build view: Bubbles (tray, default) or List (the "All build
  tools" sheet), `openrct2.touch.defaultBuildView` in
  `ParkChromeModel`. Picker next to "Always use simplified iPhone layout"
  in the desktop File menu and in View → Options (identifier
  `openrct2.touch.defaultBuildView`).

## Native panels on iOS (`touch/shared-panels`)

CJ: "all native mac panels come to ios too, all using ideally shared reused
views", entered "from the named menu item in compact layout". Branch
`touch/shared-panels` from `research/shared-chrome` (2383d9d5b2).

What moved:

- C++: every platform-neutral panel body left `macos/platform/MacNativeUI.mm`
  for `shared/chrome-core/ChromePanels.{h,cpp}` (compiled for both through
  `cmake/touch/UiSources.cmake`): config bools, cheats, themes, campaign
  targets, recent news, custom currency, debug paint, transparency, view
  clipping, asset packs, shortcut list, changelog text, version string, all
  as `OpenRCT2Chrome*` C bridges. MacNativeUI.mm keeps only Mac glue (title
  browsers, UI Lab and Style Lab, desktop-chrome gates).
- Swift: the panel views moved to ChromeKit, one implementation each:
  `ChromeSettingsPanels.swift` (Options, Cheats, Themes, Custom Currency,
  Debug Paint, Transparency, View Clipping, Asset Packs, Shortcut Keys),
  `ChromeInfoPanels.swift` (Recent Messages, About, Changelog, Object Load
  Error, New Campaign, progress card, and `ChromePanelContent`, the kind →
  view switch), `ChromePanelStyle.swift` (`#if os(macOS)` styling only:
  dense Form with small controls and segmented tabs on the Mac, inset-grouped
  List with one section per tab, 44 pt rows and Dynamic Type on iOS) and
  `ChromePanelBridges.swift` (kinds, requests, presenter, `@_silgen_name`
  bridges, `@_cdecl` entry points). Deleted Mac copies:
  `MacOptionsCheats.swift`, `MacRecentNews.swift`, `MacAboutPanel.swift`;
  `MacDensePanels.swift` became `MacPanelPresenter.swift`.

The presenter: C++ calls `OpenRCT2ChromePanelShow(kind, arg, text, detail)`;
ChromeKit forwards to `ChromePanels.presenter` (`ChromePanelPresenting`).

- Mac: `MacPanelPresenter` (registered from `MacNativeChromeAttach`, before
  the `OPENRCT2_MAC_GLASS=0` check) hosts each kind in the same
  `MacDensePanelHost` / `MacGlassPanelHost` NSPanel with the old titles and
  sizes, adds the Mac-only Options → Interface rows (glass size, news toast
  edge, icon tint, toolbar buttons) and records shortcut chords. UI Lab
  native/classic gating is unchanged (the C++ checks the same surface ids
  through `OpenRCT2MacUINativeEnabled`). `MacConfigKey` and
  `OpenRCT2MacNativeConfig*` stay as thin aliases for the glass HUD.
- iOS: `ParkChromePanelCenter` (`ios/platform/chrome/ParkChromePanels.swift`),
  owned by `ParkChromeSession`. `ParkChromeRootView` gained one inert anchor
  (`ParkChromePanelAnchor`: medium/large page sheet with inline title and
  Close, as the Build list sheet) and a bottom overlay for the progress /
  network status card (glass, no hit testing). The container stays visible
  while a panel, prompt or card is up, so panels also work on the title
  screen.

Entry points: `NativeWindowHooks.cpp` now routes on macOS and iOS
(`OPENRCT2_NATIVE_PANELS`); `MobileChromePolicy::ShouldSkipWindowCreate`
asks it on iOS too. So the existing named items open the shared panels:
compact layout status menu → Messages; pause menu → More → Options, Cheats,
About; View sheet → Windows → View clipping, Transparency; the Mac-interface
toolbar on iOS (desktop mode) → File → About / Options, View → View
Clipping / Transparency Options, Cheats → Cheats, Debug → Debug Paint (when
debugging tools are on), news button; and engine-triggered windows and
prompts. `WindowClass::about` is now routed too (Mac: gated by the UI Lab
"about" surface). No menu items were added.

Async prompts: `Chrome::PromptConfirm` / `PromptText` give each prompt an
id and a callback; the platform answers through `OpenRCT2ChromePromptResolve`.
The Mac answers inside `NSAlert runModal`, and the C++ drains the answer
before returning, so the Mac flow is as synchronous as before. iOS shows a
SwiftUI alert (over the panel sheet when one is open; a text field for text
input) and answers later. Answers always run from `DrainPanelPrompts()`,
called from the platform chrome tick (`NativeChromeTick` /
`MacNativeChromeTick`) on the game loop. The iOS SDL game loop runs on the
main thread (SDL's UIKit bootstrap calls `SDL_main` there; the chrome tick
and the SwiftUI callbacks share it), so panel setters called from SwiftUI
run on the right thread, exactly as on the Mac; prompt answers are still
deferred to the tick so they never run inside a SwiftUI callback. Prompts
copy what they need (peep id, ride id, track path, window class + number for
`WindowBase*` text input) and look it up again when the answer arrives. The
save, fire-staff and demolish/refurbish prompts pause single-player games
until answered, as the classic windows do. The save prompt's Save path now
continues the load/quit after a successful save (classic
`WindowSavePromptCallback`); the old Mac path dropped it.

Progress / network status: main thread only (worker-thread opens keep the
classic window, as before). iOS shows the shared `ChromeProgressPanel` in a
non-blocking glass card at the bottom centre.

Skipped (with reasons):

- Change-shortcut chord recording (`MacChangeShortcutAlert`): records a
  hardware key chord with an AppKit event monitor; no touch equivalent. iOS
  shows the shortcut list with Remove and Reset All, without Change….
- Glass Style Lab (`MacGlassStyleLab.swift`): tunes NSGlassEffectView knobs
  of Mac NSPanels and plates only.
- UI Lab (`MacUILab.swift`): toggles Mac native vs classic surfaces and Mac
  HUD prefs; iOS has no classic-surface switch for these panels.
- The error toast stays Mac-only (not a panel).

No compact-layout entry point (not invented): Themes, Custom Currency, Asset
Packs and Shortcut Keys open only from the classic Options window, which the
native Options replaces; Changelog / Contributors open from the classic About
window (the native About has no such buttons) and New Version from the title
menu when an update exists. New Campaign opens from the engine Marketing tab
and Object Load Error when a park loads with missing objects.

Note for CJ: native Options has only the toggles the Mac panel had; the
classic Options settings it lacks (language, currency, UI scale, autosave,
...) are no longer reachable on iOS, the same as on the Mac with UI Lab
Options set to native.

Verification (worktree): `./scripts/build-macos.sh` passed;
`./scripts/build-ios.sh device` passed (unsigned bundle, using the main
checkout's prebuilt `vendor/` deps); headless 1000 ticks, checksum
25232284e49cf2cb000000000000000000000000. Not run on a device or in the
Simulator, and the Mac Glass app was not launched.

## Native Options complete (`touch/options-complete`)

CJ: "Native Options gains the missing settings, plus rows that open Themes,
Currency, Asset Packs and Shortcuts; About gets Changelog and Contributors.
Shared, so Mac gets them too."

- `shared/chrome-core/ChromeOptions.cpp` (new) holds every classic Options
  setting behind one key space (`OpenRCT2ChromeOption*`). Each key writes the
  same Config field and runs the same side effects as `Options.cpp`
  (`Config::Save`, language reload with fallback, `ContextTriggerResize` /
  cursor scale for UI scale, `RefreshVideo`, VSync, audio device / title
  music restart, `Pause`/`Resume`, ride music stop, `PeepUpdateNames`, early
  completion game action on servers, toolbar / scenario-select invalidation,
  window resize for enlarged UI / left buttons, RCT1 path checks). Volume and
  gamepad sliders save when the drag ends (classic saves them on close).
  Platform hiding lives in `OpenRCT2ChromeOptionVisible`.
- `ChromeOptionsPanel` uses the classic tabs and groups: Display, Rendering,
  Culture, Audio, Interface, Controls, Misc, Advanced. Mac: segmented tabs
  over a dense grouped Form (panel 460×480). iPhone/iPad: a list of the tabs,
  each pushing a page of sections inside the panel sheet.
- Rows opening the related panels go through the engine
  (`ContextOpenWindow`), so the native hooks show the shared panels:
  Interface → Edit themes…, Culture → Custom currency… (selects the custom
  currency first, as the classic dropdown does), Controls → Shortcut keys…,
  Advanced → Asset packs…. On iPhone/iPad the new panel replaces the Options
  sheet.
- About gains Changelog… and Contributors… (classic About buttons); Mac About
  panel is 40 pt taller.
- The old raw Uncap FPS / VSync toggles became the classic frame rate limit
  picker (same two fields). Native-only extras kept: transparent water,
  weather gloom, confirmation prompt, and the Mac glass HUD rows in
  Interface.

Hidden on iPhone/iPad (no replacement): fullscreen mode, resolution and
minimise-on-focus-loss (UIKit owns the window; `SetFullscreenMode` is a no-op
on iOS), trap cursor (no cursor to trap), centre toolbar buttons (the classic
top toolbar is never created on iOS), RCT1 path (no directory picker).
Drawing engine is hidden where only one engine is built (iOS has OpenGL
disabled), and "use native load/save window" where the UI context has no file
picker, as classic does. Not mapped: the Emscripten export/import buttons
(web build only).

### Fix: native panels never opened on iOS; status bar hidden (CJ, 2026-12-11)

Branch `touch/ios-panels-fix`. CJ saw the classic in-game Options window on
the Duo. Root cause, from the device console: every request logged
`panel N refused: no presenter registered`. `ParkChromeSession` registered
its panel presenter in `init`, but `attach(to:)` begins with `detach()`,
which unregisters that presenter, so `OpenRCT2ChromePanelShow` always
returned false and the engine fell back to the classic window. The
presenter is now registered in `attach(to:)` after the detach. Proof on
CJ's iPhone Duo: `native panel options kind=1 mainThread=1 shown=1`, and a
screenshot of the inner display showed the native Options sheet over the
park with no classic window.

- `PresentPanel` logs one stderr line per presentation (surface, kind,
  main thread, shown); the Swift bridge logs why a panel is refused.
- The iOS system status bar (time, Wi-Fi, battery) is hidden: on chrome
  attach the SDL window is made borderless, which SDL's UIKit view
  controller maps to `prefersStatusBarHidden`.

## iOS Interface parity and the labs (`touch/ios-interface-labs`)

- Shared Interface rows: `ChromeInterfaceRows` (ChromeKit
  `ChromeLabPanels.swift`, moved from the Mac presenter) is the Options →
  Interface glass section on both platforms: Glass UI size, News toast (Mac),
  tint toolbar icons by group, and the glass toolbar buttons list. The prefs
  (`ChromeUILabPrefs`, the glass toolbar visibility, `ChromeGlassStyleKnobs`)
  moved to ChromeKit `ChromeInterfacePrefs.swift` with the same
  `openrct2.mac.ui.*` keys and defaults; the Mac keeps its old names as
  aliases. The presenter's `optionsInterfaceRows()` is gone.
- On iOS these rows drive the shared desktop toolbar (Mac interface on the
  open Duo / iPad): button visibility (Debug follows Debugging tools, as on
  the Mac), icon tint, and Glass UI size (multiplies the 1.3 touch scale and
  the 62 pt button pitch; also the bottom pills).
- Hidden on iOS: News toast (iOS has no news toast); Multiplayer and Chat
  toolbar buttons (multiplayer is outside the touch release, so the iOS
  toolbar never shows them).
- Labs: `ChromeGlassStyleLabPanel` and `ChromeUILabPanel` (shared) open
  through the panel presenter as `ChromePanelKind.glassStyleLab` /
  `.uiLab`. Mac: Develop menu ⌥⌘U / ⌥⌘G, same floating utility panels and
  sizes as before. iOS: Mac interface → Debug menu → UI Lab… / Glass Style
  Lab… (Debug button shows when Debugging tools is on). The compact layout
  has no debug/develop entry, so none was added.
- Style Lab knobs are the shared `chromeGlassBase` on iOS too
  (`.chromeGlassStyleLabTokens()` on the iOS chrome root, so the glass
  controls, browsers and panel sheets follow live). Tint and Force darkAqua
  are Mac-only (they style the AppKit NSGlassEffectView panels).
- UI Lab gates iOS: chrome-core `NativeSurfaceEnabled` now asks the shared
  Swift gate (`OpenRCT2ChromeUINativeEnabled`) on iOS as well, covering the
  panels, alerts, progress and network status; the iOS scenario picker
  (`OpenNativeScenarioSelect`) and saved-game load/save browser
  (`NativeLoadSaveOpen`, park type) check `scenarioSelect` / `loadPark` /
  `savePark`. Hidden on iOS: Title / startup, Park glass HUD, macOS menu
  bar (Mac-only chrome with no iOS classic fallback). Same defaults as the
  Mac, so iOS progress now uses the classic engine window unless "Prefer
  classic in-game progress" is turned off.
