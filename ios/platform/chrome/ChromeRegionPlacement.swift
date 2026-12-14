/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

// Pure placement math for the iPhone/iPad park chrome. No UIKit or SwiftUI:
// the host measures the environment (safe area, size classes, bar edge,
// reserved regions), the SwiftUI `ChromeRegionLayout` measures the controls,
// and this file decides where everything goes. ios/tests/ChromeRegionTests
// compiles this file alone on the Mac host and checks the placements.
//
// Coordinates are leading-based: x grows from the leading edge, so the same
// math serves left-to-right and right-to-left layouts.

import CoreGraphics

/// Where a chrome control lives.
enum ChromeRegion: String, CaseIterable, Hashable {
    /// Status (leading) and pause/speed (trailing) along the top safe edge.
    case topBar
    /// View/rotate (leading thumb) and Build (trailing thumb) along the bottom.
    case bottomBar
    /// Vertical rail on the trailing edge, used when the system puts vertical
    /// bars on the trailing edge (iPhone Duo). Pause at its top, Build at its
    /// bottom.
    case trailingRail
    /// The top bar split around a vertical fold (iPhone Duo inner display,
    /// half-folded): status stays in the leading pane, pause/speed in the trailing
    /// pane, and nothing crosses the fold.
    case innerDisplayToolbar
}

/// The park chrome controls.
enum ChromeSlot: String, CaseIterable, Hashable {
    case status
    case playback
    case view
    case build
}

/// Which park chrome the scene shows.
enum ChromeInterfaceMode: String, Equatable {
    /// The touch layout: status, pause/speed, View/rotate and Build thumbs.
    case simplified
    /// The Mac Liquid Glass toolbar and status panels, for large screens.
    case desktop
}

enum ChromeSizeClass: Equatable {
    case compact
    case regular
}

enum ChromeAxis: Equatable {
    case horizontal
    case vertical
}

/// The edge where the system places vertical bars (iOS 27.1+), leading-based.
enum ChromeBarEdge: Equatable {
    case leading
    case trailing
}

/// Directional (leading/trailing) insets.
struct ChromeInsets: Equatable {
    var top: CGFloat = 0
    var leading: CGFloat = 0
    var bottom: CGFloat = 0
    var trailing: CGFloat = 0

    static let zero = ChromeInsets()
}

/// Everything the placement depends on. All rects are in the container's
/// leading-based coordinate space.
struct ChromeRegionInputs: Equatable {
    var containerSize: CGSize = .zero
    /// Corner-adapted safe-area insets of the container.
    var safeArea: ChromeInsets = .zero
    var horizontalSizeClass: ChromeSizeClass = .compact
    var verticalSizeClass: ChromeSizeClass = .regular
    /// Edge of the system vertical bar, when the system places one (iOS 27.1
    /// `verticalBarEdge` / `toolbarVerticalEdge`). Nil on earlier systems and
    /// on hardware without vertical bars.
    var verticalBarEdge: ChromeBarEdge?
    /// Frame of the system bar layout region on the trailing edge (iOS 27.1
    /// `layoutGuide(for: .bar(onEdge:extent:))`). Nil falls back to the
    /// trailing safe-area inset.
    var trailingBarFrame: CGRect?
    /// Active occlusion reserved regions (and the status bar), which controls
    /// must not overlap.
    var occlusions: [CGRect] = []
    /// Active division reserved regions (a fold), which controls must not span.
    var divisions: [CGRect] = []
    /// User preference: View and Build trade bottom edges.
    var swapBottomControls = false
}

struct ChromeRegionMetrics: Equatable {
    /// Gap between the safe area and the chrome, so the glass bloom stays off
    /// the physical edge.
    var edgeInset: CGFloat = 12
    /// Gap between neighbouring controls.
    var spacing: CGFloat = 12
    /// Gap between controls inside one glass cluster.
    var clusterSpacing: CGFloat = 8
    /// HIG minimum hit target.
    var minimumTarget: CGFloat = 44

    static let standard = ChromeRegionMetrics()
}

/// Stack directions the controls should use. Decided from the inputs alone,
/// before measuring, so the views can lay themselves out.
struct ChromeAxes: Equatable {
    var view: ChromeAxis
    var playback: ChromeAxis
    var buildTray: ChromeAxis
    /// In a horizontal Build tray, the hammer comes first (leading) when Build
    /// sits on the leading edge, so the tray opens toward the middle.
    var buildHammerLeads: Bool
}

struct ChromeSlotPlacement: Equatable {
    var region: ChromeRegion
    var frame: CGRect
}

struct ChromeRegionPlacement: Equatable {
    var regions: [ChromeRegion: CGRect]
    var slots: [ChromeSlot: ChromeSlotPlacement]

    /// Interactive frames, for pass-through hit testing.
    var hitFrames: [CGRect] {
        ChromeSlot.allCases.compactMap { slots[$0]?.frame }
    }
}

enum ChromeRegionPlanner {
    /// The rect controls may occupy: safe area minus the edge inset.
    static func content(_ inputs: ChromeRegionInputs, _ metrics: ChromeRegionMetrics) -> CGRect {
        let safe = inputs.safeArea
        let minX = safe.leading + metrics.edgeInset
        let minY = safe.top + metrics.edgeInset
        let maxX = inputs.containerSize.width - safe.trailing - metrics.edgeInset
        let maxY = inputs.containerSize.height - safe.bottom - metrics.edgeInset
        return CGRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
    }

    /// The trailing rail, when the system puts vertical bars on the trailing
    /// edge. Prefers the system bar region; falls back to the trailing
    /// safe-area strip when it is at least one hit target wide, else a
    /// one-target column just inside the safe area.
    static func trailingRail(_ inputs: ChromeRegionInputs, _ metrics: ChromeRegionMetrics) -> CGRect? {
        guard inputs.verticalBarEdge == .trailing else {
            return nil
        }
        let content = content(inputs, metrics)
        let top = content.minY
        let bottom = content.maxY
        if let bar = inputs.trailingBarFrame, bar.width >= metrics.minimumTarget {
            let minY = max(bar.minY, top)
            let maxY = min(bar.maxY, bottom)
            return CGRect(x: bar.minX, y: minY, width: bar.width, height: max(0, maxY - minY))
        }
        let width = inputs.containerSize.width
        if inputs.safeArea.trailing >= metrics.minimumTarget {
            return CGRect(
                x: width - inputs.safeArea.trailing, y: top,
                width: inputs.safeArea.trailing, height: max(0, bottom - top))
        }
        return CGRect(
            x: content.maxX - metrics.minimumTarget, y: top,
            width: metrics.minimumTarget, height: max(0, bottom - top))
    }

    /// A vertical fold crossing the top bar, if any.
    static func verticalDivision(_ inputs: ChromeRegionInputs, _ metrics: ChromeRegionMetrics) -> CGRect? {
        let content = content(inputs, metrics)
        return inputs.divisions.first { division in
            division.height >= division.width
                && division.minX > content.minX
                && division.maxX < content.maxX
                && division.minY <= content.minY + metrics.minimumTarget
                && division.maxY >= content.minY
        }
    }

    /// Trailing limit of the top and bottom bars (the rail takes the rest).
    static func barsMaxX(_ inputs: ChromeRegionInputs, _ metrics: ChromeRegionMetrics) -> CGFloat {
        let content = content(inputs, metrics)
        guard let rail = trailingRail(inputs, metrics) else {
            return content.maxX
        }
        return min(content.maxX, rail.minX - metrics.spacing)
    }

    static func regions(_ inputs: ChromeRegionInputs, _ metrics: ChromeRegionMetrics) -> [ChromeRegion: CGRect] {
        let content = content(inputs, metrics)
        let maxX = barsMaxX(inputs, metrics)
        let barWidth = max(0, maxX - content.minX)
        var regions: [ChromeRegion: CGRect] = [:]
        let top = CGRect(x: content.minX, y: content.minY, width: barWidth, height: metrics.minimumTarget)
        if verticalDivision(inputs, metrics) != nil {
            regions[.innerDisplayToolbar] = top
        } else {
            regions[.topBar] = top
        }
        regions[.bottomBar] = CGRect(
            x: content.minX, y: content.maxY - metrics.minimumTarget,
            width: barWidth, height: metrics.minimumTarget)
        if let rail = trailingRail(inputs, metrics) {
            regions[.trailingRail] = rail
        }
        return regions
    }

    /// Length of a stack of `count` hit targets.
    static func stackLength(count: Int, _ metrics: ChromeRegionMetrics) -> CGFloat {
        guard count > 0 else {
            return 0
        }
        return CGFloat(count) * metrics.minimumTarget + CGFloat(count - 1) * metrics.clusterSpacing
    }

    /// `buildTrayItems` counts the tray buttons, not the hammer.
    static func axes(
        _ inputs: ChromeRegionInputs,
        buildTrayItems: Int,
        _ metrics: ChromeRegionMetrics = .standard
    ) -> ChromeAxes {
        let content = content(inputs, metrics)
        let rail = trailingRail(inputs, metrics)
        let view: ChromeAxis = inputs.verticalSizeClass == .compact ? .horizontal : .vertical
        let playback: ChromeAxis = rail == nil ? .horizontal : .vertical

        // The tray grows up from the hammer; it must clear the top row (or the
        // pause/speed stack at the top of the rail).
        let available: CGFloat
        if let rail {
            let playbackReserve = stackLength(count: 2, metrics) + metrics.spacing
            available = rail.height - playbackReserve
        } else {
            available = content.height - metrics.minimumTarget - metrics.spacing
        }
        let trayLength = stackLength(count: buildTrayItems + 1, metrics)
        let buildTray: ChromeAxis = trayLength <= available ? .vertical : .horizontal
        let buildLeading = rail == nil && inputs.swapBottomControls
        return ChromeAxes(view: view, playback: playback, buildTray: buildTray, buildHammerLeads: buildLeading)
    }

    /// Widest the status capsule may be, given the measured pause/speed width.
    static func statusWidthLimit(
        _ inputs: ChromeRegionInputs,
        playbackWidth: CGFloat,
        _ metrics: ChromeRegionMetrics = .standard
    ) -> CGFloat {
        let content = content(inputs, metrics)
        var maxX = barsMaxX(inputs, metrics)
        if trailingRail(inputs, metrics) == nil {
            maxX -= playbackWidth + metrics.spacing
        }
        if let division = verticalDivision(inputs, metrics) {
            maxX = min(maxX, division.minX - metrics.spacing)
        }
        return max(metrics.minimumTarget, maxX - content.minX)
    }

    /// Widest the Build cluster may be: a horizontal tray runs from the
    /// hammer toward the middle and stops short of View/rotate on the bottom
    /// bar, so it stays inside the corner-adapted safe area. A wider tray
    /// scrolls inside this width (`BuildCluster`). Never below one target.
    static func buildWidthLimit(
        _ inputs: ChromeRegionInputs,
        viewWidth: CGFloat,
        _ metrics: ChromeRegionMetrics = .standard
    ) -> CGFloat {
        let content = content(inputs, metrics)
        let farEdge = content.minX + viewWidth + metrics.spacing
        let hammerEdge: CGFloat
        if let rail = trailingRail(inputs, metrics) {
            hammerEdge = rail.midX + metrics.minimumTarget / 2
        } else {
            // Build at either end of the bottom bar (swap puts it leading);
            // View/rotate takes the other end. Same span both ways.
            hammerEdge = barsMaxX(inputs, metrics)
        }
        return max(metrics.minimumTarget, hammerEdge - farEdge)
    }

    /// Simplified on compact screens (iPhone, the iPhone Duo outer display)
    /// and whenever a fold divides the screen (a half-folded Duo); the
    /// desktop chrome on a regular-by-regular screen with no fold (the open
    /// Duo inner display, iPad). Space decides, not the device or hinge.
    static func interfaceMode(_ inputs: ChromeRegionInputs, alwaysSimplified: Bool) -> ChromeInterfaceMode {
        guard !alwaysSimplified, inputs.divisions.isEmpty,
              inputs.horizontalSizeClass == .regular, inputs.verticalSizeClass == .regular else {
            return .simplified
        }
        return .desktop
    }

    /// Places measured controls. Missing sizes leave their slot out.
    static func place(
        _ inputs: ChromeRegionInputs,
        sizes: [ChromeSlot: CGSize],
        _ metrics: ChromeRegionMetrics = .standard
    ) -> ChromeRegionPlacement {
        let content = content(inputs, metrics)
        let regions = regions(inputs, metrics)
        let rail = trailingRail(inputs, metrics)
        let maxX = barsMaxX(inputs, metrics)
        let topRegion: ChromeRegion = regions[.innerDisplayToolbar] != nil ? .innerDisplayToolbar : .topBar
        let swap = rail == nil && inputs.swapBottomControls

        var slots: [ChromeSlot: ChromeSlotPlacement] = [:]
        let playbackSize = sizes[.playback] ?? .zero
        let statusLimit = statusWidthLimit(inputs, playbackWidth: playbackSize.width, metrics)
        let statusSize = sizes[.status].map { CGSize(width: min($0.width, statusLimit), height: $0.height) }
        let rowHeight = max(statusSize?.height ?? 0, rail == nil ? playbackSize.height : 0)

        if let size = statusSize {
            let y = content.minY + (rowHeight - size.height) / 2
            slots[.status] = ChromeSlotPlacement(
                region: topRegion,
                frame: CGRect(origin: CGPoint(x: content.minX, y: y), size: size))
        }
        if let size = sizes[.playback] {
            if let rail {
                slots[.playback] = ChromeSlotPlacement(
                    region: .trailingRail,
                    frame: CGRect(origin: CGPoint(x: rail.midX - size.width / 2, y: rail.minY), size: size))
            } else {
                let y = content.minY + (rowHeight - size.height) / 2
                slots[.playback] = ChromeSlotPlacement(
                    region: topRegion,
                    frame: CGRect(origin: CGPoint(x: maxX - size.width, y: y), size: size))
            }
        }
        if let size = sizes[.view] {
            let x = swap ? maxX - size.width : content.minX
            slots[.view] = ChromeSlotPlacement(
                region: .bottomBar,
                frame: CGRect(origin: CGPoint(x: x, y: content.maxY - size.height), size: size))
        }
        if var size = sizes[.build] {
            let limit = buildWidthLimit(inputs, viewWidth: sizes[.view]?.width ?? 0, metrics)
            size.width = min(size.width, limit)
            if let rail {
                // Keep the hammer column centred on the rail; a horizontal tray
                // extends toward the leading side.
                let x = rail.midX + min(size.width, metrics.minimumTarget) / 2 - size.width
                slots[.build] = ChromeSlotPlacement(
                    region: .trailingRail,
                    frame: CGRect(origin: CGPoint(x: x, y: rail.maxY - size.height), size: size))
            } else {
                let x = swap ? content.minX : maxX - size.width
                slots[.build] = ChromeSlotPlacement(
                    region: .bottomBar,
                    frame: CGRect(origin: CGPoint(x: x, y: content.maxY - size.height), size: size))
            }
        }

        for slot in ChromeSlot.allCases {
            guard var placement = slots[slot] else {
                continue
            }
            placement.frame = displaced(
                placement.frame,
                topAnchored: slot == .status || slot == .playback,
                occlusions: inputs.occlusions,
                metrics: metrics)
            slots[slot] = placement
        }
        return ChromeRegionPlacement(regions: regions, slots: slots)
    }

    /// Moves a top-anchored frame below, or a bottom-anchored frame above, any
    /// occlusion it overlaps.
    static func displaced(
        _ frame: CGRect,
        topAnchored: Bool,
        occlusions: [CGRect],
        metrics: ChromeRegionMetrics
    ) -> CGRect {
        var frame = frame
        // Each pass clears at least one occlusion; bounded by their count.
        for _ in 0 ..< occlusions.count {
            guard let hit = occlusions.first(where: { $0.intersects(frame) }) else {
                break
            }
            frame.origin.y = topAnchored
                ? hit.maxY + metrics.clusterSpacing
                : hit.minY - metrics.clusterSpacing - frame.height
        }
        return frame
    }
}
