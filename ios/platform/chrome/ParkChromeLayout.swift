/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI
import UIKit

/// Build tray buttons: the catalog build tools plus "All build tools".
let parkChromeBuildTrayItemCount = ChromeMenuCatalog.build.count + 1

/// Layout inputs measured by the UIKit host, read by the SwiftUI root view.
/// Hit frames flow back the other way so the host can pass every touch that
/// misses a control through to the park.
@Observable
final class ParkChromeLayoutContext {
    var inputs = ChromeRegionInputs()
    @ObservationIgnored var isRightToLeft = false
    @ObservationIgnored private(set) var hitFrames: [CGRect] = []

    /// Called from `ChromeRegionLayout.placeSubviews`; stores physical frames.
    func record(_ placement: ChromeRegionPlacement, in bounds: CGRect) {
        hitFrames = placement.hitFrames.map { frame in
            var physical = frame
            if isRightToLeft {
                physical.origin.x = bounds.width - frame.maxX
            }
            return physical.offsetBy(dx: bounds.minX, dy: bounds.minY)
        }
    }
}

private struct ChromeSlotKey: LayoutValueKey {
    static let defaultValue: ChromeSlot? = nil
}

extension View {
    /// Tags a park chrome control for `ChromeRegionLayout`.
    func chromeSlot(_ slot: ChromeSlot) -> some View {
        layoutValue(key: ChromeSlotKey.self, value: slot)
    }
}

/// Places the tagged park chrome controls with `ChromeRegionPlanner`.
/// Coordinates are leading-based; SwiftUI mirrors the layout in RTL.
struct ChromeRegionLayout: Layout {
    var inputs: ChromeRegionInputs
    var metrics: ChromeRegionMetrics = .standard
    var onPlace: ((ChromeRegionPlacement, CGRect) -> Void)?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: inputs.containerSize)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var inputs = inputs
        inputs.containerSize = bounds.size

        var bySlot: [ChromeSlot: LayoutSubview] = [:]
        for subview in subviews {
            if let slot = subview[ChromeSlotKey.self] {
                bySlot[slot] = subview
            }
        }

        var sizes: [ChromeSlot: CGSize] = [:]
        for slot in [ChromeSlot.playback, .view, .build] {
            if let subview = bySlot[slot] {
                sizes[slot] = subview.sizeThatFits(.unspecified)
            }
        }
        if let toolbar = bySlot[.toolbar],
           let pane = ChromeRegionPlanner.innerToolbarFrame(
               inputs, playbackWidth: sizes[.playback]?.width ?? 0, metrics) {
            let ideal = toolbar.sizeThatFits(.unspecified)
            sizes[.toolbar] = CGSize(width: min(ideal.width, pane.width), height: ideal.height)
        }
        if let status = bySlot[.status] {
            let limit = ChromeRegionPlanner.statusWidthLimit(
                inputs, playbackWidth: sizes[.playback]?.width ?? 0, metrics)
            sizes[.status] = status.sizeThatFits(ProposedViewSize(width: limit, height: nil))
        }

        let placement = ChromeRegionPlanner.place(inputs, sizes: sizes, metrics)
        for (slot, subview) in bySlot {
            guard let frame = placement.slots[slot]?.frame else {
                continue
            }
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(frame.size))
        }
        onPlace?(placement, bounds)
    }
}

/// Full-scene container above SDL's Metal view. It measures the layout
/// environment for `ChromeRegionLayout` and passes through every touch that
/// misses a placed chrome control.
final class ParkChromePassThroughView: UIView {
    var layoutContext: ParkChromeLayoutContext?
    var swapBottomControls: () -> Bool = { false }
    /// Last hinge report (iOS 27.1+); nil when the device has no hinge.
    private var hingeOpen: Bool?

    override init(frame: CGRect) {
        super.init(frame: frame)
        registerForTraitChanges(
            [UITraitVerticalSizeClass.self, UITraitHorizontalSizeClass.self, UITraitLayoutDirection.self]
        ) { (view: ParkChromePassThroughView, _) in
            view.setNeedsLayout()
        }
        if #available(iOS 27.1, *) {
            registerForTraitChanges(
                UITraitCollection.systemTraitsAffectingVerticalBarEdge
            ) { (view: ParkChromePassThroughView, _) in
                view.setNeedsLayout()
            }
            // iPhone Duo: show the inner-display tool strip only while open.
            addInteraction(UIHingeInteraction { [weak self] _, update in
                guard let self else {
                    return
                }
                let open: Bool?
                switch update.hinge?.status {
                case .partiallyOpen, .fullyOpen:
                    open = true
                case .closed:
                    open = false
                default:
                    open = nil
                }
                if open != self.hingeOpen {
                    self.hingeOpen = open
                    self.setNeedsLayout()
                }
            })
        }
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateLayoutInputs()
    }

    /// Reads the environment at layout time (never cached between passes).
    func updateLayoutInputs() {
        guard let layoutContext else {
            return
        }
        let rtl = effectiveUserInterfaceLayoutDirection == .rightToLeft
        layoutContext.isRightToLeft = rtl
        let size = bounds.size
        // Leading-based rect from a physical one.
        func directional(_ rect: CGRect) -> CGRect {
            guard rtl else {
                return rect
            }
            var mirrored = rect
            mirrored.origin.x = size.width - rect.maxX
            return mirrored
        }

        let safe = directionalEdgeInsets(for: .safeArea(cornerAdaptation: .horizontal))
        var inputs = ChromeRegionInputs()
        inputs.containerSize = size
        inputs.safeArea = ChromeInsets(
            top: safe.top, leading: safe.leading, bottom: safe.bottom, trailing: safe.trailing)
        inputs.horizontalSizeClass = traitCollection.horizontalSizeClass == .regular ? .regular : .compact
        inputs.verticalSizeClass = traitCollection.verticalSizeClass == .compact ? .compact : .regular
        inputs.swapBottomControls = swapBottomControls()
        inputs.hingeOpen = hingeOpen

        if let window, let statusBar = window.windowScene?.statusBarManager?.statusBarFrame,
           !statusBar.isEmpty {
            let local = convert(statusBar, from: window).intersection(bounds)
            if !local.isNull, !local.isEmpty {
                inputs.occlusions.append(directional(local))
            }
        }

        if #available(iOS 27.1, *) {
            switch traitCollection.verticalBarEdge {
            case .leading:
                inputs.verticalBarEdge = .leading
            case .trailing:
                inputs.verticalBarEdge = .trailing
                let extent = ChromeRegionMetrics.standard.minimumTarget
                    + 2 * ChromeRegionMetrics.standard.clusterSpacing
                let bar = layoutGuide(for: .bar(onEdge: NSDirectionalRectEdge.trailing, extent: extent)).layoutFrame
                if !bar.isEmpty {
                    inputs.trailingBarFrame = directional(bar)
                }
            default:
                inputs.verticalBarEdge = nil
            }
            for region in reservedRegions(kind: .occlusion) where region.isActive {
                inputs.occlusions.append(directional(region.frame))
            }
            for region in reservedRegions(kind: .division) where region.isActive {
                inputs.divisions.append(directional(region.frame))
            }
        }

        if layoutContext.inputs != inputs {
            layoutContext.inputs = inputs
        }
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hit = super.hitTest(point, with: event), hit !== self else {
            return nil
        }
        // SwiftUI glass controls hit-test as the hosting view itself, so the
        // full-scene host would swallow every park touch. Only accept points
        // on a placed control (with a small slop); everything else reaches SDL.
        let frames = layoutContext?.hitFrames ?? []
        guard frames.contains(where: { $0.insetBy(dx: -4, dy: -4).contains(point) }) else {
            return nil
        }
        return hit
    }
}
