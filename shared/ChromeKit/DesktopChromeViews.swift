/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Locked UX (CJ): Option 1 gold layered dual-top Liquid Glass — separate
 * horizontal capsules matching kWidgetOrderLeftGroup / RightGroup. No full-span
 * top clear bar. Uniform .glass buttons (Construct ride not prominent).
 * Shared by the Mac HUD and the large-screen iPhone/iPad chrome. On the Mac,
 * menu buttons pop up an AppKit menu; on iOS they are SwiftUI menus.
 *****************************************************************************/

import SwiftUI
#if os(macOS)
import AppKit
#endif

/// What the desktop toolbar shows and where its clicks go.
struct DesktopToolbarContext {
    var isPaused = false
    var isMuted = false
    var speed: UInt8 = 1
    /// In-game sprites where available, else SF Symbols.
    var useInGameIcons = true
    var tintIcons = false
    /// Larger than 1 for touch (44 pt targets).
    var scale: CGFloat = 1
    /// Measured width of one button plus spacing, when the 34 pt × scale
    /// estimate is off (touch sizes grow faster than the glyph).
    var buttonPitch: CGFloat?
    /// Accessibility identifier prefix ("openrct2.mac" on the Mac).
    var identifierPrefix = "openrct2.mac"
    var isShown: (ChromeToolbarItem) -> Bool = { _ in true }
    /// A click on a command button, or on a menu button when `menuContent` is nil.
    var onClick: (ChromeToolbarItem, DesktopButtonAnchor) -> Void = { _, _ in }
    /// SwiftUI menu contents for a menu button (iOS). Nil pops up via `onClick`.
    var menuContent: ((ChromeToolbarItem) -> AnyView)?
}

/// The platform view under a toolbar button, for AppKit menu pop-ups.
final class DesktopButtonAnchor {
    #if os(macOS)
    weak var view: NSView?
    #endif
}

#if os(macOS)
typealias ToolbarButtonAnchor = DesktopButtonAnchor

/// Captures the AppKit view under a glass button so NSMenu can pop up relative to it.
struct ToolbarButtonAnchorReader: NSViewRepresentable {
    let anchor: DesktopButtonAnchor

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        DispatchQueue.main.async { anchor.view = view }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { anchor.view = nsView }
    }
}
#endif

/// Frames of the desktop chrome's interactive glass (groups, overflow
/// buttons, panels) in the `desktopChromeSpace` coordinate space, so a
/// full-scene touch host can pass every other touch through to the park.
struct DesktopHitFramesKey: PreferenceKey {
    static let defaultValue: [CGRect] = []
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value += nextValue()
    }
}

let desktopChromeSpace = "openrct2.desktopChrome"

extension View {
    /// Reports this view's frame as a touch target of the desktop chrome.
    func desktopHitFrame() -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: DesktopHitFramesKey.self,
                    value: [proxy.frame(in: .named(desktopChromeSpace))])
            }
        }
    }
}

/// Left / right tool capsules that stay inside `availableWidth`. Excess icons go in `…`.
struct DesktopToolbar: View {
    let availableWidth: CGFloat
    let context: DesktopToolbarContext

    private struct GroupSpec {
        let items: [ChromeToolbarItem]
        let unionID: String
        let tint: Color
        let opacity: Double
    }

    private var scale: CGFloat { context.scale }

    private var leftGroups: [GroupSpec] {
        [
            GroupSpec(
                items: ChromeToolbarItem.ordered(in: .playback).filter(context.isShown),
                unionID: "playback", tint: GlassChrome.session, opacity: 0.20),
            GroupSpec(
                items: ChromeToolbarItem.ordered(in: .camera).filter(context.isShown),
                unionID: "camera", tint: GlassChrome.session, opacity: 0.12),
        ].filter { !$0.items.isEmpty }
    }

    private var rightGroups: [GroupSpec] {
        [
            GroupSpec(
                items: ChromeToolbarItem.ordered(in: .construct).filter(context.isShown),
                unionID: "construct", tint: GlassChrome.construct, opacity: 0.18),
            GroupSpec(
                items: ChromeToolbarItem.ordered(in: .manage).filter(context.isShown),
                unionID: "manage", tint: GlassChrome.manage, opacity: 0.14),
        ].filter { !$0.items.isEmpty }
    }

    /// Approx width of one glass circle + spacing at the given scale.
    private var buttonPitch: CGFloat { context.buttonPitch ?? 34 * scale }
    private var groupChrome: CGFloat { 28 * scale }
    private var gap: CGFloat { 10 * scale }

    var body: some View {
        let plan = fitPlan(width: availableWidth)
        return HStack(alignment: .center, spacing: gap) {
            ForEach(Array(plan.left.enumerated()), id: \.offset) { _, group in
                groupView(group)
            }
            Spacer(minLength: 8)
            ForEach(Array(plan.right.enumerated()), id: \.offset) { _, group in
                groupView(group)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private func groupView(_ group: FittedGroup) -> some View {
        DesktopToolGroup(
            items: group.visible,
            unionID: group.spec.unionID,
            plateTint: group.spec.tint,
            plateOpacity: group.spec.opacity,
            overflow: group.overflow,
            context: context)
        .desktopHitFrame()
    }

    private struct FittedGroup {
        let spec: GroupSpec
        var visible: [ChromeToolbarItem]
        var overflow: [ChromeToolbarItem] = []
    }

    private struct FitPlan {
        var left: [FittedGroup] = []
        var right: [FittedGroup] = []
    }

    private func groupWidth(itemCount: Int) -> CGFloat {
        guard itemCount > 0 else { return 0 }
        return groupChrome + CGFloat(itemCount) * buttonPitch
    }

    private func fitPlan(width: CGFloat) -> FitPlan {
        var plan = FitPlan()
        // Budget half the row for each side (minus spacer / padding).
        let sideBudget = max(80, (width - 40) / 2)

        func pack(groups: [GroupSpec]) -> [FittedGroup] {
            var fitted: [FittedGroup] = []
            var used: CGFloat = 0

            func overflowPayload(from index: Int, prefix: [ChromeToolbarItem] = []) -> [ChromeToolbarItem] {
                var overflow = prefix
                overflow.append(contentsOf: groups[index].items)
                if index + 1 < groups.count {
                    overflow.append(contentsOf: groups[(index + 1)...].flatMap(\.items))
                }
                var seen = Set<ChromeToolbarItem.ID>()
                return overflow.filter { seen.insert($0.id).inserted }
            }

            for (groupIndex, spec) in groups.enumerated() {
                let gapCost = fitted.isEmpty ? 0 : gap
                let required = groupWidth(itemCount: spec.items.count)
                if used + gapCost + required <= sideBudget {
                    used += gapCost + required
                    fitted.append(FittedGroup(spec: spec, visible: spec.items))
                    continue
                }

                var visibleCount = 0
                for count in spec.items.indices {
                    let candidateCount = count + 1
                    let candidateWidth = groupWidth(itemCount: candidateCount + 1)
                    if used + gapCost + candidateWidth <= sideBudget {
                        visibleCount = candidateCount
                    } else {
                        break
                    }
                }
                guard visibleCount > 0 else {
                    guard var last = fitted.popLast() else { break }
                    let priorGap = fitted.isEmpty ? 0 : gap
                    used -= priorGap + groupWidth(itemCount: last.visible.count)

                    let originalLast = last.visible
                    var keepCount = originalLast.count
                    while keepCount > 0 && used + priorGap + groupWidth(itemCount: keepCount + 1) > sideBudget {
                        keepCount -= 1
                    }
                    guard keepCount > 0 else { break }

                    last.visible = Array(originalLast.prefix(keepCount))
                    let displaced = Array(originalLast.dropFirst(keepCount))
                    last.overflow = overflowPayload(from: groupIndex, prefix: displaced)
                    used += priorGap + groupWidth(itemCount: keepCount + 1)
                    fitted.append(last)
                    break
                }

                let overflow = overflowPayload(from: groupIndex, prefix: Array(spec.items.dropFirst(visibleCount)))

                used += gapCost + groupWidth(itemCount: visibleCount + 1)
                fitted.append(FittedGroup(
                    spec: spec,
                    visible: Array(spec.items.prefix(visibleCount)),
                    overflow: overflow))
                break
            }
            return fitted
        }

        plan.left = pack(groups: leftGroups)
        plan.right = pack(groups: rightGroups)
        return plan
    }
}

/// One capsule of toolbar buttons on a shared tinted glass plate.
struct DesktopToolGroup: View {
    let items: [ChromeToolbarItem]
    let unionID: String
    var plateTint: Color
    var plateOpacity: Double
    var spacing: CGFloat = 6
    var overflow: [ChromeToolbarItem] = []
    let context: DesktopToolbarContext

    private struct OverflowControl: Identifiable {
        let id = "overflow"
        let items: [ChromeToolbarItem]
    }

    private enum GroupControl: Identifiable {
        case toolbar(ChromeToolbarItem)
        case overflow(OverflowControl)

        var id: String {
            switch self {
            case let .toolbar(item):
                return "toolbar-\(item.rawValue)"
            case .overflow:
                return "overflow"
            }
        }
    }

    private var controls: [GroupControl] {
        var arranged = items.map(GroupControl.toolbar)
        if !overflow.isEmpty {
            arranged.append(.overflow(OverflowControl(items: overflow)))
        }
        return arranged
    }

    var body: some View {
        ChromeToolbarGroup(
            items: controls,
            unionID: unionID,
            plateTint: plateTint,
            plateOpacity: plateOpacity,
            dimming: 0.28,
            spacing: spacing,
            scale: context.scale
        ) { control in
            switch control {
            case let .toolbar(item):
                DesktopToolbarButton(
                    item: item,
                    iconTint: context.tintIcons ? plateTint : nil,
                    context: context)
            case let .overflow(overflow):
                DesktopToolbarOverflowButton(
                    items: overflow.items,
                    tint: context.tintIcons ? plateTint : nil,
                    context: context)
            }
        }
    }
}

private struct DesktopToolbarOverflowButton: View {
    let items: [ChromeToolbarItem]
    let tint: Color?
    let context: DesktopToolbarContext

    private var scale: CGFloat { context.scale }

    private var uniqueItems: [ChromeToolbarItem] {
        var seen = Set<ChromeToolbarItem.ID>()
        return items.filter { seen.insert($0.id).inserted }
    }

    var body: some View {
        Menu {
            ForEach(uniqueItems) { item in
                if item.opensMenu, let menuContent = context.menuContent {
                    Menu {
                        menuContent(item)
                    } label: {
                        Label(item.help, systemImage: item.sfSymbol)
                    }
                } else {
                    Button {
                        context.onClick(item, DesktopButtonAnchor())
                    } label: {
                        Label(item.help, systemImage: item.sfSymbol)
                    }
                }
            }
        }
        label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13 * scale, weight: .semibold))
                .frame(width: 18 * scale, height: 18 * scale)
                .foregroundStyle(GlassChrome.iconForeground(tint))
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .help("More tools")
        .accessibilityLabel("More tools")
        .accessibilityIdentifier("\(context.identifierPrefix).overflow")
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(scale >= 1.5 ? .large : .regular)
    }
}

struct DesktopToolbarButton: View {
    let item: ChromeToolbarItem
    var iconTint: Color? = nil
    let context: DesktopToolbarContext
    @Environment(\.colorScheme) private var colorScheme
    @State private var anchor = DesktopButtonAnchor()

    private var scale: CGFloat { context.scale }

    var body: some View {
        if item.opensMenu, let menuContent = context.menuContent {
            Menu {
                menuContent(item)
            } label: {
                label
            }
            .menuStyle(.button)
            .styled(item: item, context: context)
        } else {
            Button {
                context.onClick(item, anchor)
            } label: {
                label
            }
            .styled(item: item, context: context)
            #if os(macOS)
            .background(ToolbarButtonAnchorReader(anchor: anchor))
            #endif
        }
    }

    private var label: some View {
        toolbarGlyph
            .frame(width: 18 * scale, height: 18 * scale)
    }

    @ViewBuilder
    private var toolbarGlyph: some View {
        let fg = GlassChrome.iconForeground(iconTint, scheme: colorScheme)
        if context.useInGameIcons, let image = ChromeToolbarIconStore.image(for: item, muted: context.isMuted) {
            Image(chromePlatformImage: image)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
                .foregroundStyle(fg)
                // Soft multiply so g2 sprites pick up group hue without washing out.
                .opacity(iconTint == nil ? 1 : (colorScheme == .dark ? 0.92 : 0.88))
                .colorMultiply(iconTint == nil ? .white : fg)
        } else {
            Image(systemName: resolvedSFSymbol)
                .font(.system(size: 13 * scale, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(fg)
        }
    }

    private var resolvedSFSymbol: String {
        if item == .pause {
            return context.isPaused ? "play.fill" : "pause.fill"
        }
        if item == .mute {
            return context.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill"
        }
        return item.sfSymbol
    }
}

private extension View {
    func styled(item: ChromeToolbarItem, context: DesktopToolbarContext) -> some View {
        help(item.help)
            .accessibilityLabel(item.help)
            .accessibilityIdentifier("\(context.identifierPrefix).widx.\(item.rawValue)")
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(context.scale >= 1.5 ? .large : .regular)
    }
}

/// The rows of one toolbar menu as SwiftUI menu content (iOS pop-ups).
struct DesktopMenuRows: View {
    let entries: [ChromeMenuEntry]
    var isChecked: (ChromeCommand) -> Bool = ChromeToolbarMenus.isChecked
    let onSelect: (ChromeCommand) -> Void

    var body: some View {
        ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
            switch entry {
            case .separator:
                Divider()
            case let .command(title, command, _, _):
                if isChecked(command) {
                    Button(title, systemImage: "checkmark") { onSelect(command) }
                } else {
                    Button(title) { onSelect(command) }
                }
            }
        }
    }
}
