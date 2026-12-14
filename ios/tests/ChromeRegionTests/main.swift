/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

// Host self-check for ios/platform/chrome/ChromeRegionPlacement.swift.
// Run with ios/tests/ChromeRegionTests/run.sh. Device geometries are
// representative inputs (container, safe area, size classes, bar edge, fold),
// not exact hardware values: the checks assert relationships (which region,
// which edge, no overlap with the fold or rail), not pixel positions.

import CoreGraphics
import Foundation

var failures = 0
var checks = 0

func expect(_ condition: Bool, _ message: String, file: String = #file, line: Int = #line) {
    checks += 1
    if !condition {
        failures += 1
        print("  FAIL (line \(line)): \(message)")
    }
}

/// Representative control sizes: status capsule, pause (no speed chip),
/// View/rotate cluster per axis, closed Build hammer.
func sizes(view axis: ChromeAxis, statusWidth: CGFloat = 360) -> [ChromeSlot: CGSize] {
    [
        .status: CGSize(width: statusWidth, height: 44),
        .playback: CGSize(width: 44, height: 44),
        .view: axis == .vertical ? CGSize(width: 44, height: 96) : CGSize(width: 96, height: 44),
        .build: CGSize(width: 44, height: 44),
    ]
}

let buildTrayItems = 8 // seven build tools plus "All build tools"
let m = ChromeRegionMetrics.standard

func run(_ name: String, _ inputs: ChromeRegionInputs, _ body: (ChromeAxes, ChromeRegionPlacement) -> Void) {
    let axes = ChromeRegionPlanner.axes(inputs, buildTrayItems: buildTrayItems)
    let placement = ChromeRegionPlanner.place(inputs, sizes: sizes(view: axes.view))
    let before = failures
    body(axes, placement)
    let frames = ChromeSlot.allCases.compactMap { slot -> String? in
        guard let slotPlacement = placement.slots[slot] else { return nil }
        let f = slotPlacement.frame
        return "\(slot.rawValue)=\(slotPlacement.region.rawValue)"
            + "(\(Int(f.minX)),\(Int(f.minY)) \(Int(f.width))x\(Int(f.height)))"
    }
    print("\(failures == before ? "PASS" : "FAIL") \(name)")
    print("     axes view=\(axes.view) playback=\(axes.playback) tray=\(axes.buildTray)")
    print("     " + frames.joined(separator: " "))
}

func commonChecks(_ inputs: ChromeRegionInputs, _ p: ChromeRegionPlacement) {
    let bounds = CGRect(origin: .zero, size: inputs.containerSize)
    let safe = CGRect(
        x: inputs.safeArea.leading, y: inputs.safeArea.top,
        width: inputs.containerSize.width - inputs.safeArea.leading - inputs.safeArea.trailing,
        height: inputs.containerSize.height - inputs.safeArea.top - inputs.safeArea.bottom)
    let frames = ChromeSlot.allCases.compactMap { p.slots[$0]?.frame }
    expect(frames.count == 4, "all four slots placed")
    for slot in ChromeSlot.allCases {
        guard let f = p.slots[slot]?.frame else { continue }
        expect(bounds.contains(f), "\(slot) inside the container")
        expect(f.width >= m.minimumTarget && f.height >= m.minimumTarget, "\(slot) at least 44 pt")
        if p.slots[slot]?.region != .trailingRail {
            expect(safe.insetBy(dx: m.edgeInset - 0.5, dy: m.edgeInset - 0.5).contains(f),
                   "\(slot) inside the safe area plus edge inset")
        }
    }
    for i in 0 ..< frames.count {
        for j in (i + 1) ..< frames.count {
            expect(!frames[i].intersects(frames[j]), "slots \(i) and \(j) do not overlap")
        }
    }
    for division in inputs.divisions {
        for f in frames {
            expect(!f.intersects(division), "no control spans the fold")
        }
    }
    let status = p.slots[.status]!.frame
    let playback = p.slots[.playback]!.frame
    let view = p.slots[.view]!.frame
    let build = p.slots[.build]!.frame
    expect(status.minX < playback.minX, "status leading of pause/speed")
    expect(status.minY < view.minY && status.minY < build.minY, "status on the top edge")
    expect(playback.minY < build.minY, "pause/speed above Build")
    expect(view.minX < build.minX, "View leading, Build trailing")
}

// iPhone portrait: regular height -> View stacked, tray grows up.
let phonePortrait = ChromeRegionInputs(
    containerSize: CGSize(width: 402, height: 874),
    safeArea: ChromeInsets(top: 62, leading: 0, bottom: 34, trailing: 0),
    horizontalSizeClass: .compact, verticalSizeClass: .regular)
run("iPhone portrait", phonePortrait) { axes, p in
    commonChecks(phonePortrait, p)
    expect(axes.view == .vertical, "View/rotate stacked in portrait")
    expect(axes.buildTray == .vertical, "Build tray opens upward")
    expect(p.regions[.trailingRail] == nil, "no rail")
    expect(p.slots[.status]!.region == .topBar && p.slots[.playback]!.region == .topBar, "top bar")
    expect(p.slots[.status]!.frame.minY == 62 + 12, "status at safe top + edge inset")
    expect(p.slots[.build]!.frame.maxY == 874 - 34 - 12, "Build at safe bottom - edge inset")
    expect(p.slots[.status]!.frame.maxX <= p.slots[.playback]!.frame.minX - m.spacing,
           "status capped before pause/speed")
}

// iPhone landscape: compact height, asymmetric horizontal insets.
let phoneLandscape = ChromeRegionInputs(
    containerSize: CGSize(width: 874, height: 402),
    safeArea: ChromeInsets(top: 0, leading: 62, bottom: 21, trailing: 62),
    horizontalSizeClass: .regular, verticalSizeClass: .compact)
run("iPhone landscape (compact height)", phoneLandscape) { axes, p in
    commonChecks(phoneLandscape, p)
    expect(axes.view == .horizontal, "View/rotate side by side in compact height")
    expect(axes.buildTray == .horizontal, "Build tray opens sideways when short")
    expect(p.slots[.status]!.frame.minX == 62 + 12, "status clears the leading inset")
    expect(p.slots[.playback]!.frame.maxX == 874 - 62 - 12, "pause clears the trailing inset")
}

// iPad regular/regular.
let iPad = ChromeRegionInputs(
    containerSize: CGSize(width: 1032, height: 1376),
    safeArea: ChromeInsets(top: 24, leading: 0, bottom: 20, trailing: 0),
    horizontalSizeClass: .regular, verticalSizeClass: .regular)
run("iPad regular", iPad) { axes, p in
    commonChecks(iPad, p)
    expect(axes.view == .vertical && axes.buildTray == .vertical, "stacked View, upward tray")
    expect(p.slots[.status]!.frame.width == 360, "status at its natural width")
}

// iPhone Duo outer display, system vertical bar on the trailing edge, no
// system bar region (pre-27.1 style fallback via the trailing inset).
let duoOuter = ChromeRegionInputs(
    containerSize: CGSize(width: 820, height: 390),
    safeArea: ChromeInsets(top: 0, leading: 20, bottom: 12, trailing: 70),
    horizontalSizeClass: .regular, verticalSizeClass: .compact,
    verticalBarEdge: .trailing,
    occlusions: [CGRect(x: 760, y: 0, width: 60, height: 30)])
run("iPhone Duo outer (trailing bar edge)", duoOuter) { axes, p in
    commonChecks(duoOuter, p)
    let rail = p.regions[.trailingRail]
    expect(rail == CGRect(x: 750, y: 12, width: 70, height: 390 - 12 - 12 - 12), "rail = trailing inset strip")
    expect(axes.playback == .vertical, "speed chip stacks in the rail")
    expect(p.slots[.playback]!.region == .trailingRail && p.slots[.build]!.region == .trailingRail,
           "pause and Build on the rail")
    expect(p.slots[.view]!.region == .bottomBar && p.slots[.view]!.frame.minX == 20 + 12, "View on the leading thumb")
    expect(p.slots[.status]!.frame.minX == 32, "status leading top")
    expect(abs(p.slots[.playback]!.frame.midX - rail!.midX) < 0.5, "pause centred on the rail")
    expect(p.slots[.playback]!.frame.minY >= 30, "pause below the status-bar occlusion")
    expect(p.slots[.status]!.frame.maxX <= rail!.minX - m.spacing, "status stops before the rail")
}

// Same, with the iOS 27.1 bar layout region available.
var duoOuterBar = duoOuter
duoOuterBar.trailingBarFrame = CGRect(x: 756, y: 0, width: 64, height: 390)
run("iPhone Duo outer (27.1 bar region)", duoOuterBar) { _, p in
    commonChecks(duoOuterBar, p)
    expect(p.regions[.trailingRail]?.minX == 756 && p.regions[.trailingRail]?.width == 64, "rail = bar region")
}

// iPhone Duo inner display, half-folded: near-square regular/regular with a
// vertical division (the fold) down the middle. The simplified chrome stays
// on, split around the fold.
let duoInner = ChromeRegionInputs(
    containerSize: CGSize(width: 1000, height: 900),
    safeArea: ChromeInsets(top: 30, leading: 0, bottom: 20, trailing: 0),
    horizontalSizeClass: .regular, verticalSizeClass: .regular,
    divisions: [CGRect(x: 494, y: 0, width: 12, height: 900)])
run("iPhone Duo inner (half-folded)", duoInner) { axes, p in
    commonChecks(duoInner, p)
    let fold = duoInner.divisions[0]
    expect(p.regions[.innerDisplayToolbar] != nil && p.regions[.topBar] == nil, "inner display toolbar region")
    expect(p.slots[.status]!.region == .innerDisplayToolbar, "status in the inner display toolbar")
    expect(p.slots[.status]!.frame.maxX <= fold.minX - m.spacing, "status stays in the leading pane")
    expect(p.slots[.playback]!.frame.minX >= fold.maxX, "pause/speed in the trailing pane")
    expect(axes.view == .vertical, "View stacked")
}
// A wide status would cross the fold: it must be capped instead.
let wideInner = ChromeRegionPlanner.place(duoInner, sizes: sizes(view: .vertical, statusWidth: 700))
expect(wideInner.slots[.status]!.frame.maxX <= 494 - m.spacing, "wide status capped at the fold")

// Interface mode: the desktop (Mac) chrome only on a regular-by-regular
// screen with no fold, and never when the user keeps the simplified layout.
var duoInnerOpen = duoInner
duoInnerOpen.divisions = []
let ipadLandscape = ChromeRegionInputs(
    containerSize: CGSize(width: 1376, height: 1032),
    safeArea: ChromeInsets(top: 24, leading: 0, bottom: 20, trailing: 0),
    horizontalSizeClass: .regular, verticalSizeClass: .regular)
func mode(_ inputs: ChromeRegionInputs, simplified: Bool = false) -> ChromeInterfaceMode {
    ChromeRegionPlanner.interfaceMode(inputs, alwaysSimplified: simplified)
}
expect(mode(duoInnerOpen) == .desktop, "open Duo inner display: desktop chrome")
expect(mode(ipadLandscape) == .desktop, "iPad: desktop chrome")
expect(mode(duoInner) == .simplified, "half-folded Duo (fold reported): simplified")
expect(mode(duoOuter) == .simplified, "Duo outer display: simplified")
expect(mode(phonePortrait) == .simplified, "iPhone portrait: simplified")
var phoneLandscapeRegularWidth = phonePortrait
phoneLandscapeRegularWidth.horizontalSizeClass = .regular
phoneLandscapeRegularWidth.verticalSizeClass = .compact
expect(mode(phoneLandscapeRegularWidth) == .simplified, "large iPhone landscape (compact height): simplified")
expect(mode(duoInnerOpen, simplified: true) == .simplified, "setting keeps the simplified layout (Duo)")
expect(mode(ipadLandscape, simplified: true) == .simplified, "setting keeps the simplified layout (iPad)")
var horizontalFold = duoInnerOpen
horizontalFold.divisions = [CGRect(x: 0, y: 444, width: 1000, height: 12)]
expect(mode(horizontalFold) == .simplified, "any fold (horizontal too): simplified")
print("PASS-CHECK interface modes: duo-open=\(mode(duoInnerOpen)) duo-half=\(mode(duoInner)) outer=\(mode(duoOuter))")

// Swap preference (no rail): Build leading, View trailing; ignored on the rail.
var swapped = phonePortrait
swapped.swapBottomControls = true
let swappedPlacement = ChromeRegionPlanner.place(swapped, sizes: sizes(view: .vertical))
expect(swappedPlacement.slots[.build]!.frame.minX < swappedPlacement.slots[.view]!.frame.minX, "swap trades edges")
expect(ChromeRegionPlanner.axes(swapped, buildTrayItems: buildTrayItems).buildHammerLeads, "hammer leads when leading")
var swappedRail = duoOuter
swappedRail.swapBottomControls = true
expect(ChromeRegionPlanner.place(swappedRail, sizes: sizes(view: .horizontal)).slots[.build]!.region == .trailingRail,
       "swap ignored on the rail")

// Open Build tray. A horizontal tray is clamped to the room between the
// hammer and View/rotate (it scrolls inside that width); the reported hit
// frame is the clamped tray. A vertical tray is only chosen when it fits.
let openTrayLength = ChromeRegionPlanner.stackLength(count: buildTrayItems + 1, m)
func checkOpenTray(_ name: String, _ inputs: ChromeRegionInputs) {
    let before = failures
    let axes = ChromeRegionPlanner.axes(inputs, buildTrayItems: buildTrayItems)
    var open = sizes(view: axes.view)
    open[.build] = axes.buildTray == .horizontal
        ? CGSize(width: openTrayLength, height: 44)
        : CGSize(width: 44, height: openTrayLength)
    let closed = ChromeRegionPlanner.place(inputs, sizes: sizes(view: axes.view))
    let p = ChromeRegionPlanner.place(inputs, sizes: open)
    let build = p.slots[.build]!.frame
    let view = p.slots[.view]!.frame
    let hammer = closed.slots[.build]!.frame
    let content = ChromeRegionPlanner.content(inputs, m)
    expect(build.width >= m.minimumTarget && build.height >= m.minimumTarget, "\(name): tray at least 44 pt")
    expect(!build.intersects(view), "\(name): open tray clear of View/rotate")
    expect(p.hitFrames.contains(build), "\(name): hit frame is the placed (clamped) tray")
    let limit = ChromeRegionPlanner.buildWidthLimit(inputs, viewWidth: view.width, m)
    if axes.buildTray == .horizontal {
        expect(build.width <= limit + 0.5, "\(name): horizontal tray within its width limit")
        expect(build.height == 44, "\(name): horizontal tray one row")
        if !axes.buildHammerLeads {
            expect(build.maxX == hammer.maxX, "\(name): hammer end stays put")
        } else {
            expect(build.minX == hammer.minX, "\(name): hammer end stays put (leading)")
        }
        if p.slots[.build]!.region != .trailingRail {
            expect(build.minX >= content.minX && build.maxX <= content.maxX, "\(name): tray inside the safe content")
        }
    } else {
        expect(build.minY >= content.minY && build.maxY <= content.maxY, "\(name): vertical tray fits the height")
        expect(!build.intersects(p.slots[.status]!.frame) && !build.intersects(p.slots[.playback]!.frame),
               "\(name): vertical tray clear of the top row")
    }
    let scrolls = axes.buildTray == .horizontal && openTrayLength > build.width
    print("\(failures == before ? "PASS" : "FAIL") open tray \(name): axis=\(axes.buildTray)"
        + " frame=(\(Int(build.minX)),\(Int(build.minY)) \(Int(build.width))x\(Int(build.height)))"
        + " content=\(Int(openTrayLength)) scrolls=\(scrolls)")
}
checkOpenTray("iPhone portrait", phonePortrait)
checkOpenTray("iPhone landscape", phoneLandscape)
checkOpenTray("iPhone landscape swapped", { var i = phoneLandscape; i.swapBottomControls = true; return i }())
checkOpenTray("iPad", iPad)
checkOpenTray("Duo outer", duoOuter)
checkOpenTray("Duo outer bar region", duoOuterBar)
checkOpenTray("Duo inner half-folded", duoInner)
// Small compact-height screen (4-inch class landscape): the tray overflows.
let smallLandscape = ChromeRegionInputs(
    containerSize: CGSize(width: 568, height: 320),
    safeArea: ChromeInsets(top: 0, leading: 0, bottom: 0, trailing: 0),
    horizontalSizeClass: .compact, verticalSizeClass: .compact)
checkOpenTray("small landscape", smallLandscape)
checkOpenTray("small landscape swapped", { var i = smallLandscape; i.swapBottomControls = true; return i }())
// A short, narrow window (e.g. a small iPad window): horizontal and overflowing.
let shortNarrow = ChromeRegionInputs(
    containerSize: CGSize(width: 375, height: 420),
    safeArea: ChromeInsets(top: 24, leading: 0, bottom: 20, trailing: 0),
    horizontalSizeClass: .compact, verticalSizeClass: .regular)
checkOpenTray("short narrow window", shortNarrow)
let smallOpen = ChromeRegionPlanner.place(smallLandscape, sizes: {
    var s = sizes(view: .horizontal); s[.build] = CGSize(width: openTrayLength, height: 44); return s }())
expect(smallOpen.slots[.build]!.frame.width < openTrayLength, "small landscape: tray clamped (scrolls)")

print("\(checks - failures)/\(checks) checks passed")
exit(failures == 0 ? 0 : 1)
