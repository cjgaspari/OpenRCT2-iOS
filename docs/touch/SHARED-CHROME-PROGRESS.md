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
| 3. ChromeKit models, menu catalog, glass tokens, bridge set | B | `touch/chromekit` | in progress | | | |
| 4. Shared scenario picker + load/save views | B | `touch/shared-browsers` | not started | | | |
| 5. iPhone ParkChromeRootView + ChromeRegion layout | - | `touch/iphone-chrome-region` | not started | | | |
| 6. Mac toolbar to SwiftUI glass, labs to debug menu | - | `touch/mac-swiftui-toolbar` | not started | | | |
| 7. Duo inner display via hinge | - | `touch/duo-inner-display` | not started | | | |

## Notes
