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
                items: ChromeToolbarItem.playback.filter(context.isShown),
                unionID: "playback", tint: GlassChrome.session, opacity: 0.20),
            GroupSpec(
                items: ChromeToolbarItem.camera.filter(context.isShown),
                unionID: "camera", tint: GlassChrome.session, opacity: 0.12),
        ].filter { !$0.items.isEmpty }
    }

    private var rightGroups: [GroupSpec] {
        [
            GroupSpec(
                items: ChromeToolbarItem.construct.filter(context.isShown),
                unionID: "construct", tint: GlassChrome.construct, opacity: 0.18),
            GroupSpec(
                items: ChromeToolbarItem.manage.filter(context.isShown),
                unionID: "manage", tint: GlassChrome.manage, opacity: 0.14),
        ].filter { !$0.items.isEmpty }
    }

    /// Approx width of one glass circle + spacing at the given scale.
    private var buttonPitch: CGFloat { context.buttonPitch ?? 34 * scale }
    private var groupChrome: CGFloat { 28 * scale }
    private var gap: CGFloat { 10 * scale }
    private var overflowSlot: CGFloat { 40 * scale }

    var body: some View {
        let plan = fitPlan(width: availableWidth)
        return HStack(alignment: .center, spacing: gap) {
            ForEach(Array(plan.left.enumerated()), id: \.offset) { _, group in
                groupView(group)
            }
            if !plan.leftOverflow.isEmpty {
                overflowMenu(plan.leftOverflow, tint: context.tintIcons ? GlassChrome.session : nil)
            }
            Spacer(minLength: 8)
            if !plan.rightOverflow.isEmpty {
                overflowMenu(plan.rightOverflow, tint: context.tintIcons ? GlassChrome.manage : nil)
            }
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
            context: context)
        .desktopHitFrame()
    }

    private struct FittedGroup {
        let spec: GroupSpec
        let visible: [ChromeToolbarItem]
    }

    private struct FitPlan {
        var left: [FittedGroup] = []
        var right: [FittedGroup] = []
        var leftOverflow: [ChromeToolbarItem] = []
        var rightOverflow: [ChromeToolbarItem] = []
    }

    private func groupWidth(itemCount: Int) -> CGFloat {
        guard itemCount > 0 else { return 0 }
        return groupChrome + CGFloat(itemCount) * buttonPitch
    }

    private func fitPlan(width: CGFloat) -> FitPlan {
        var plan = FitPlan()
        // Budget half the row for each side (minus spacer / padding).
        let sideBudget = max(80, (width - 40) / 2)

        func pack(groups: [GroupSpec]) -> (fitted: [FittedGroup], overflow: [ChromeToolbarItem]) {
            var fitted: [FittedGroup] = []
            var overflow: [ChromeToolbarItem] = []
            var used: CGFloat = 0
            for (index, spec) in groups.enumerated() {
                var visible: [ChromeToolbarItem] = []
                for item in spec.items {
                    let nextCount = visible.count + 1
                    let widthIfAdded = groupWidth(itemCount: nextCount)
                    let groupDelta = widthIfAdded - groupWidth(itemCount: visible.count)
                    let gapCost: CGFloat = (fitted.isEmpty && visible.isEmpty) ? 0 : (visible.isEmpty ? gap : 0)
                    if used + gapCost + groupDelta <= sideBudget - (overflow.isEmpty ? 0 : overflowSlot) {
                        if visible.isEmpty { used += gapCost }
                        visible.append(item)
                        used += groupDelta
                    } else {
                        overflow.append(item)
                    }
                }
                if !visible.isEmpty {
                    fitted.append(FittedGroup(spec: spec, visible: visible))
                } else if index == 0, !spec.items.isEmpty {
                    // Always keep at least the first icon of the first group if possible.
                    let first = spec.items[0]
                    if groupWidth(itemCount: 1) <= sideBudget {
                        fitted.append(FittedGroup(spec: spec, visible: [first]))
                        used += groupWidth(itemCount: 1)
                        overflow.append(contentsOf: spec.items.dropFirst())
                    } else {
                        overflow.append(contentsOf: spec.items)
                    }
                } else {
                    overflow.append(contentsOf: spec.items)
                }
            }
            return (fitted, overflow)
        }

        let leftPacked = pack(groups: leftGroups)
        let rightPacked = pack(groups: rightGroups)
        plan.left = leftPacked.fitted
        plan.leftOverflow = leftPacked.overflow
        plan.right = rightPacked.fitted
        plan.rightOverflow = rightPacked.overflow
        return plan
    }

    @ViewBuilder
    private func overflowMenu(_ items: [ChromeToolbarItem], tint: Color?) -> some View {
        Menu {
            ForEach(items) { item in
                if item.opensMenu, let menuContent = context.menuContent {
                    Menu(item.help) {
                        menuContent(item)
                    }
                } else {
                    Button(item.help) {
                        context.onClick(item, DesktopButtonAnchor())
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 14 * scale, weight: .semibold))
                .frame(width: 18 * scale, height: 18 * scale)
                .foregroundStyle(GlassChrome.iconForeground(tint))
        }
        .menuStyle(.button)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(scale >= 1.5 ? .large : .regular)
        .help("More tools")
        .accessibilityLabel("More tools")
        .desktopHitFrame()
    }
}

/// One capsule of toolbar buttons on a shared tinted glass plate.
struct DesktopToolGroup: View {
    let items: [ChromeToolbarItem]
    let unionID: String
    var plateTint: Color
    var plateOpacity: Double
    var spacing: CGFloat = 6
    let context: DesktopToolbarContext

    var body: some View {
        ChromeToolbarGroup(
            items: items,
            unionID: unionID,
            plateTint: plateTint,
            plateOpacity: plateOpacity,
            dimming: 0.28,
            spacing: spacing,
            scale: context.scale
        ) { item in
            DesktopToolbarButton(
                item: item,
                iconTint: context.tintIcons ? plateTint : nil,
                context: context)
        }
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

/// Cash, guests and rating on a green-tinted glass plate.
struct DesktopStatusPanel: View {
    @Environment(\.chromeGlass) private var glass
    let cash: String
    let guests: String
    let rating: String
    var scale: CGFloat = 1
    var identifier = "openrct2.mac.status"

    var body: some View {
        VStack(alignment: .leading, spacing: 4 * scale) {
            Label(cash, systemImage: "banknote")
            Label(guests, systemImage: "person.2.fill")
            Label(rating, systemImage: "star.fill")
        }
        .font(.system(size: 11 * scale, weight: .semibold).monospacedDigit())
        .padding(.horizontal, 14 * scale)
        .padding(.vertical, 10 * scale)
        .background(
            Color.black.opacity(glass.boost(0.2)), in: RoundedRectangle(cornerRadius: 14 * scale, style: .continuous)
        )
        .glassEffect(
            glass.allowsOpacityBoosts ? GlassChrome.statusPlate(tint: GlassChrome.money, opacity: 0.32) : .regular,
            in: .rect(cornerRadius: 14 * scale)
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
        .desktopHitFrame()
    }
}

/// Date, temperature and weather on a cyan-tinted glass plate.
struct DesktopDateWeatherPanel: View {
    @Environment(\.chromeGlass) private var glass
    let date: String
    let temp: String
    let weather: String
    var scale: CGFloat = 1
    var identifier = "openrct2.mac.date"

    var body: some View {
        VStack(alignment: .trailing, spacing: 4 * scale) {
            Label(date, systemImage: "calendar")
            Label(temp, systemImage: "thermometer.medium")
            Label(weather, systemImage: "sun.max.fill")
        }
        .font(.system(size: 11 * scale, weight: .semibold))
        .padding(.horizontal, 14 * scale)
        .padding(.vertical, 10 * scale)
        .background(
            Color.black.opacity(glass.boost(0.2)), in: RoundedRectangle(cornerRadius: 14 * scale, style: .continuous)
        )
        .glassEffect(
            glass.allowsOpacityBoosts ? GlassChrome.statusPlate(tint: GlassChrome.weather, opacity: 0.30) : .regular,
            in: .rect(cornerRadius: 14 * scale)
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
        .desktopHitFrame()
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
