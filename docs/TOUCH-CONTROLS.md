# OpenRCT2 Touch controls

This document records iPad-specific input behavior on the `research/iphone` branch. The
port keeps OpenRCT2's existing mouse and keyboard paths intact and translates
touch gestures into those established actions wherever practical.

## Current mappings

| Input | Action | Design reason |
| --- | --- | --- |
| One-finger tap on UI | Primary click | Preserves ordinary OpenRCT2 button and window behavior. |
| One-finger drag on the park map | Inverted, half-speed viewport pan after a 10 px slop | Apple Maps-style: a quick tap or small movement still selects; dragging past slop pans. Placement tools keep one-finger preview movement instead of panning. |
| One-finger move with a placement tool | Move the construction preview without placing it | A finger needs pointer-like hover before committing a ride, scenery item, entrance, or exit. |
| Double tap within 390 ms during placement | Confirm placement | Deliberate confirmation prevents an initial positioning touch from placing accidentally. |
| One-finger hold for 350 ms, then drag | Paint with footpath, land, water, or clear-scenery tools | Reuses each tool's existing left-button drag callback for continuous work. |
| One-finger long press outside those paint tools | Secondary click | Provides the normal contextual/right-click action without affecting one-finger placement movement. |
| Two-finger drag | Inverted, half-speed viewport pan | Still available while a placement tool is active, and as a second navigation gesture. The first finger may land before the second without causing a tap. |
| Two-finger pinch | Zoom | A deliberate span change must dominate centroid movement, preventing ordinary pans from becoming zooms. |
| Two-finger twist during supported placement | Rotate scenery, ride construction, or track-design placement | A 15-degree turn starts rotation. Pan waits for stronger translation while a rotatable tool is active, so twisting does not move the map first. |
| Two-finger tap while a removable construction tool is active | Secondary click/remove | Mirrors a trackpad secondary click without conflicting with primary placement. |
| Two-finger hold for 350 ms over a footpath, then drag | Remove footpaths continuously | Immediate movement remains viewport pan; the stationary hold clearly selects erase intent. |
| Trackpad/mouse input | Existing pointer controls | Touch changes must not regress desktop-style play on an attached keyboard and trackpad. Viewport wheel zoom is throttled to one game zoom step per four wheel units. |
| Text field with hardware keyboard attached | Hardware keyboard input | iPadOS normally suppresses its software keyboard while hardware input is available. |
| Native park chrome (park only) | Opens or toggles the matching in-engine windows | SwiftUI Liquid Glass: status (Park) on the leading top edge, pause/speed on the trailing top edge (tap pauses; a speed, Park, or More item resumes). Leading View/rotate union (stacked in portrait, horizontal in compact-height landscape); trailing Build hammer. View sheet toolbar has uncolored zoom-out then zoom-in icons; the sheet lists view windows and visibility toggles. Hidden on title, loading, and editor scenes. |

## Gesture arbitration

Two-finger gestures begin undecided. A dominant span change becomes pinch; a
dominant angle change becomes construction rotation when the active tool
supports it; otherwise centroid translation becomes viewport pan. Footpath
erase is selected only by holding nearly still over something the engine says
is removable. This keeps the common navigation gestures available without
adding a permanent on-screen mode switch.

One-finger movement on the park map pans the viewport after a 10 px slop,
matching Apple Maps: a tap or small movement still clicks/selects. While a
placement tool is active, one-finger movement still moves the construction
preview instead of panning; two-finger pan remains available then. Paint tools
still require a hold before drag. In-game windows and controls still use
left-button dragging when the gesture does not start on the park viewport.

## Device-validation notes

- The July 16 physical-device pass accepted the full mapping above as the
  current control checkpoint. Footpath paint, single-segment removal,
  continuous removal, construction rotation, native conditional text entry,
  trackpad zoom, pan, and pinch all behaved as intended during hands-on play.
- Control feel is a physical-device gate. Thresholds are intentionally kept in
  one place in `src/openrct2-ui/UiContext.cpp` so they can be tuned without
  changing tool behavior.
- Native software-keyboard visibility remains controlled by iPadOS when a
  hardware keyboard is connected. This is expected and preserves attached
  keyboard operation.
- Scenario loading time is not currently changed by the touch layer. Slow-load
  reports should be measured separately before treating them as input debt.

## Change log

### August 30, 2026

- The app adopts regular iOS/iPadOS 27 system behavior: standard status and
  Home UI remain visible, the first upward system gesture is not deferred, and
  iPadOS owns fluid window resizing. Native park controls use corner-adapted
  margins so the system's window controls and resize affordance stay clear.

### August 28, 2026

- Park and pause top menus freeze live cash/guest ticks while open so the
  SwiftUI `Menu` does not rebuild or reset scroll.
- View-sheet zoom is uncolored and ordered zoom out, then zoom in.

### August 27, 2026

- iPhone and iPad now rotate: portrait plus both landscapes on iPhone; all four
  orientations on iPad. The software canvas resizes with the window. Compact-
  height landscape lays View and rotate side by side; the status strip drops
  metrics with `ViewThatFits` instead of overflowing. iPad Simulator screenshots
  can be landscape; iPhone Simulator LCD often stays portrait while presentation
  logs still show a swapped canvas.
- Park chrome is a single SwiftUI floating cluster. The Find My inset-sheet
  layout, Cluster/Sheet switcher, and persisted `OpenRCT2Touch.parkChromeLayout`
  key are gone.
- One-finger drag on the map pans after a 10 px slop. Taps and placement-tool
  preview movement are unchanged. Two-finger pinch, rotate, and pan remain.
- Remaining feel risk: short pans under 500 ticks still share the engine's
  right-button-drag path, which can interpret a very brief drag as a right
  click. Placement still uses two-finger pan when a tool is active.
- Build and View are separate medium-detent sheets. View sits above rotate in
  portrait and beside rotate in compact-height landscape; Build is a trailing
  untinted hammer (no labels). Tapping the status or pause side of the top bar
  pauses. Status opens Park windows; a speed, Park, or More item resumes. More
  and quit live on the pause menu.
- Quit to menu on the pause More menu uses the desktop save-before-quit path.

### July 16, 2026

- Confirmed native keyboard input works when the hardware keyboard is removed
  and remains conditional when it is attached.
- Reduced placement-twist angle from 20 to 15 degrees and delayed pan
  classification while a rotatable construction tool is active.
- Added two-finger secondary tap and hold-then-drag footpath removal.
- Physically accepted path painting/removal and the 15-degree placement
  rotation behavior without further threshold changes.
- Recorded the complete branch-specific control map and design rationale.

### July 15, 2026

- Replaced the app-owned black keyboard with a native UIKit text-input bridge.
- Widened placement double-tap timing from 300 to 390 ms.
- Added one-finger placement preview movement and hold-then-drag paint tools.
- Added the bounded two-finger construction-rotation prototype.
- Reduced attached-trackpad viewport zoom sensitivity.

### July 14, 2026

- Established inverted half-speed two-finger pan, deliberate pinch
  classification, touch-sized UI scaling, and long-press secondary action.
