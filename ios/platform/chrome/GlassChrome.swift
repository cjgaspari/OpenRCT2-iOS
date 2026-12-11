/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// Pause/speed on the trailing top edge (or the top of the trailing rail).
/// The playback capsule opens the pause/speed/more menu; while the game runs
/// faster than 1x a speed chip morphs out of it (glassEffectID) and cycles the
/// speed on tap.
struct PlaybackCluster: View {
    var model: ParkChromeModel
    var axis: ChromeAxis
    @Environment(\.chromeGlass) private var glass
    @Namespace private var namespace

    var body: some View {
        GlassEffectContainer(spacing: glass.clusterSpacing) {
            // The chip opens toward the middle of the screen so the playback
            // capsule keeps its corner: leading of it in the top bar, below it
            // on the rail.
            stack {
                if axis == .horizontal, model.speed > 1 {
                    speedChip
                }
                PauseSpeedMenu(model: model)
                    .glassEffectID("playback", in: namespace)
                if axis == .vertical, model.speed > 1 {
                    speedChip
                }
            }
        }
        .animation(.bouncy, value: model.speed > 1)
        .fixedSize()
    }

    private var stack: AnyLayout {
        axis == .vertical
            ? AnyLayout(VStackLayout(spacing: glass.clusterSpacing))
            : AnyLayout(HStackLayout(spacing: glass.clusterSpacing))
    }

    private var speedChip: some View {
        let speed = max(1, min(4, Int(model.speed)))
        return Button {
            let next = speed >= 4 ? 1 : speed + 1
            model.queue(.gameSpeed, extra: Int32(next))
        } label: {
            Text("\(speed)x")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .frame(minWidth: glass.minimumHitTarget, minHeight: glass.minimumHitTarget)
                .contentShape(Capsule())
                .glassEffect(glass.controlGlass, in: .capsule)
                .glassEffectID("speed", in: namespace)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Game speed \(speed)x")
        .accessibilityHint("Changes the game speed")
        .accessibilityIdentifier("openrct2.touch.speedChip")
    }
}

/// Tap-to-open `Menu` (not a long-press `contextMenu`): pause/resume, game
/// speed, file and settings, quit. The label shows play or pause.
struct PauseSpeedMenu: View {
    var model: ParkChromeModel
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        Menu {
            PauseSpeedMenuItems(model: model)
        } label: {
            Image(systemName: model.isPaused ? "play.fill" : "pause.fill")
                .font(.body.weight(.semibold))
                .frame(width: glass.minimumHitTarget, height: glass.minimumHitTarget)
                .contentShape(Capsule())
        }
        .menuOrder(.fixed)
        .menuStyle(.button)
        .buttonStyle(.plain)
        .glassEffect(glass.controlGlass, in: .capsule)
        .accessibilityLabel("Pause, speed, and more")
        .accessibilityHint("Opens pause, speed, and more")
        .accessibilityIdentifier("openrct2.touch.playbackMenu")
    }
}

private struct PauseSpeedMenuItems: View {
    var model: ParkChromeModel
    @State private var speedChoice: UInt8 = 1

    var body: some View {
        Group {
            Button {
                if model.isPaused {
                    model.ensurePlaying()
                } else {
                    model.ensurePaused()
                }
            } label: {
                Label(model.isPaused ? "Resume" : "Pause", systemImage: model.isPaused ? "play.fill" : "pause.fill")
            }
            .accessibilityIdentifier("openrct2.touch.pause")

            Menu("Game Speed") {
                Picker("Game Speed", selection: $speedChoice) {
                    Text("1x").tag(UInt8(1))
                    Text("2x").tag(UInt8(2))
                    Text("3x").tag(UInt8(3))
                    Text("4x").tag(UInt8(4))
                }
                .pickerStyle(.inline)
                .accessibilityIdentifier("openrct2.touch.speed")
            }

            Section("More") {
                ForEach(ChromeMenuCatalog.fileAndSettings) { item in
                    Button {
                        model.queueParkMenu(item.action)
                    } label: {
                        ChromeMenuLabel(item: item)
                    }
                }
            }

            Section {
                Button(role: .destructive) {
                    model.queue(.quitToMenu)
                } label: {
                    ChromeMenuLabel(item: ChromeMenuCatalog.quitToMenu)
                }
            }
        }
        .onAppear {
            speedChoice = max(1, min(4, model.speed))
        }
        .onChange(of: speedChoice) { _, newValue in
            let clamped = max(UInt8(1), min(UInt8(4), newValue))
            if clamped == model.speed {
                return
            }
            model.queue(.gameSpeed, extra: Int32(clamped))
        }
    }
}

/// View and rotate share one Liquid Glass capsule on the lead thumb.
/// Portrait (regular height) stacks View over rotate; compact-height landscape
/// lays them out horizontally so both stay reachable on a short screen. The
/// axis comes from `ChromeRegionPlanner.axes`.
struct ViewRotateCluster: View {
    var model: ParkChromeModel
    var axis: ChromeAxis
    @Environment(\.chromeGlass) private var glass
    @Namespace private var unionNamespace

    var body: some View {
        GlassEffectContainer(spacing: glass.clusterSpacing) {
            clusterLayout {
                unionedIcon(
                    systemImage: ChromeMenuCatalog.viewSheetSymbol,
                    label: "View",
                    identifier: "openrct2.touch.viewSheet"
                ) {
                    model.presentViewTools()
                }
                unionedIcon(
                    systemImage: ChromeMenuCatalog.rotateViewSymbol,
                    label: "Rotate view",
                    identifier: "openrct2.touch.rotate"
                ) {
                    model.queue(.rotateCW)
                }
            }
        }
        .fixedSize()
        .accessibilityIdentifier("openrct2.touch.viewRotate")
    }

    private var clusterLayout: AnyLayout {
        axis == .horizontal
            ? AnyLayout(HStackLayout(spacing: glass.clusterSpacing))
            : AnyLayout(VStackLayout(spacing: glass.clusterSpacing))
    }

    private func unionedIcon(
        systemImage: String,
        label: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .imageScale(.medium)
                .frame(width: glass.minimumHitTarget, height: glass.minimumHitTarget)
                .contentShape(Rectangle())
                .glassEffect(glass.controlGlass)
                .glassEffectUnion(id: "viewRotate", namespace: unionNamespace)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

/// Build hammer on the trailing thumb (the only tinted control). Tapping it
/// morphs a tray of build tools out of the hammer (glassEffectID); the last
/// tray button opens the full Build sheet. The tray stacks upward when it
/// fits, else sideways toward the middle of the screen. A sideways tray
/// scrolls when `ChromeRegionLayout` offers less width than it needs (the
/// planner clamps it short of View/rotate, inside the safe area); the hammer
/// stays put above the scroll view. With "Default Build view" set to List the
/// hammer opens the Build sheet instead.
struct BuildCluster: View {
    @Bindable var model: ParkChromeModel
    var trayAxis: ChromeAxis
    var hammerLeads: Bool
    @Environment(\.chromeGlass) private var glass
    @Namespace private var namespace
    @State private var isTrayOpen = false

    var body: some View {
        GlassEffectContainer(spacing: glass.clusterSpacing) {
            if trayAxis == .horizontal {
                scrollingRow
            } else {
                VStackLayout(spacing: glass.clusterSpacing) {
                    tray
                    hammer
                }
            }
        }
        .fixedSize(horizontal: trayAxis == .vertical, vertical: true)
        .onChange(of: model.defaultBuildView) { _, newValue in
            if newValue == .list {
                closeTray()
            }
        }
    }

    /// The horizontal tray: the same row as before (tray and hammer, same
    /// spacing, same glass IDs) inside a horizontal scroll view, with a clear
    /// slot where the hammer sits. The real hammer is layered over that slot,
    /// so it never scrolls away and the tray still morphs out of it.
    private var scrollingRow: some View {
        let edge: Alignment = hammerLeads ? .leading : .trailing
        return ZStack(alignment: edge) {
            ScrollView(.horizontal) {
                HStack(spacing: glass.clusterSpacing) {
                    if hammerLeads {
                        hammerSlot
                        tray
                    } else {
                        tray
                        hammerSlot
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .defaultScrollAnchor(hammerLeads ? .leading : .trailing)
            .defaultScrollAnchor(hammerLeads ? .leading : .trailing, for: .sizeChanges)
            // Clip just outside the row so the glass edge is not cut while
            // overflowing bubbles stay inside the safe area.
            .scrollClipDisabled()
            .clipShape(Rectangle().inset(by: -glass.clusterSpacing))
            hammer
                .zIndex(1)
        }
    }

    private var hammerSlot: some View {
        Color.clear
            .frame(width: glass.minimumHitTarget, height: glass.minimumHitTarget)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var tray: some View {
        if isTrayOpen {
            ForEach(ChromeMenuCatalog.build) { item in
                trayButton(
                    id: item.id,
                    systemImage: item.systemImage,
                    label: item.title,
                    identifier: "openrct2.touch.build.\(item.id)"
                ) {
                    closeTray()
                    model.queue(item.action)
                }
            }
            trayButton(
                id: "all",
                systemImage: "list.bullet",
                label: "All build tools",
                identifier: "openrct2.touch.build.all"
            ) {
                closeTray()
                model.presentBuildTools()
            }
        }
    }

    private var hammer: some View {
        Button {
            if !isTrayOpen, model.defaultBuildView == .list {
                model.presentBuildTools()
                return
            }
            withAnimation(.bouncy) {
                isTrayOpen.toggle()
            }
        } label: {
            Image(systemName: isTrayOpen ? "xmark" : ChromeMenuCatalog.buildSheetSymbol)
                .font(.body.weight(.semibold))
                .imageScale(.medium)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: glass.minimumHitTarget, height: glass.minimumHitTarget)
                .contentShape(Circle())
                .glassEffect(glass.primaryActionGlass, in: .circle)
                .glassEffectID("build", in: namespace)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isTrayOpen ? "Close build tools" : "Build")
        .accessibilityHint("Shows ride, scenery, paths, and terrain tools")
        .accessibilityIdentifier("openrct2.touch.buildSheet")
    }

    private func trayButton(
        id: String,
        systemImage: String,
        label: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .imageScale(.medium)
                .frame(width: glass.minimumHitTarget, height: glass.minimumHitTarget)
                .contentShape(Circle())
                .glassEffect(glass.controlGlass, in: .circle)
                .glassEffectID(id, in: namespace)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    private func closeTray() {
        withAnimation(.bouncy) {
            isTrayOpen = false
        }
    }
}

/// Tappable park status on the leading top edge. Opens a `Menu` (tap, not
/// long-press) with Park windows. The label drops guests, rating, and date as
/// the width `ChromeRegionLayout` offers shrinks.
struct StatusMenu: View {
    var model: ParkChromeModel
    @Environment(\.chromeGlass) private var glass
    @State private var frozenTicker: ParkTickerSnapshot?

    var body: some View {
        Menu {
            StatusMenuItems(model: model)
                .onDisappear { frozenTicker = nil }
        } label: {
            StatusStripLabel(model: model, frozen: frozenTicker)
                .frame(minHeight: glass.minimumHitTarget)
                .contentShape(Capsule())
        }
        .menuOrder(.fixed)
        .menuStyle(.button)
        .buttonStyle(.plain)
        .glassEffect(glass.controlGlass, in: .capsule)
        .fixedSize(horizontal: false, vertical: true)
        .transaction { $0.animation = nil }
        .simultaneousGesture(TapGesture().onEnded {
            frozenTicker = ParkTickerSnapshot(model)
        })
        .accessibilityLabel("Park information")
        .accessibilityHint("Opens park information")
        .accessibilityIdentifier("openrct2.touch.statusStrip")
    }
}

private struct StatusMenuItems: View {
    var model: ParkChromeModel

    var body: some View {
        Section("Park") {
            ForEach(ChromeMenuCatalog.park) { item in
                Button {
                    model.queueParkMenu(item.action)
                } label: {
                    ChromeMenuLabel(item: item)
                }
            }
        }
    }
}

private struct ParkTickerSnapshot: Equatable {
    var cash: String
    var guests: String
    var rating: String
    var date: String

    init(_ model: ParkChromeModel) {
        cash = model.cash
        guests = model.guests
        rating = model.rating
        date = model.date
    }
}

private struct StatusStripLabel: View {
    var model: ParkChromeModel
    var frozen: ParkTickerSnapshot?
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        let ticker = frozen ?? ParkTickerSnapshot(model)
        ViewThatFits(in: .horizontal) {
            metrics(ticker, includeGuests: true, includeRatingAndDate: true)
            metrics(ticker, includeGuests: true, includeRatingAndDate: false)
            metrics(ticker, includeGuests: false, includeRatingAndDate: false)
        }
        .font(.caption.weight(.semibold))
        .padding(glass.capsulePadding)
    }

    private func metrics(
        _ ticker: ParkTickerSnapshot,
        includeGuests: Bool,
        includeRatingAndDate: Bool
    ) -> some View {
        HStack(spacing: 6) {
            statusItem("banknote", ticker.cash, prototype: "$9,999,999.99", color: .green)
                .layoutPriority(1)
            if includeGuests {
                statusItem("person.3.fill", ticker.guests, prototype: "9999", color: .purple)
            }
            if includeRatingAndDate {
                statusItem("star.fill", ticker.rating, prototype: "9999", color: .yellow)
                calendarItem(ticker.date)
            }
        }
    }

    private func statusItem(_ symbol: String, _ text: String, prototype: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .symbolRenderingMode(.hierarchical)
            TabularStatusValue(text: text, prototype: prototype)
        }
    }

    private func calendarItem(_ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "calendar")
                .symbolRenderingMode(.palette)
                .foregroundStyle(.red, .white)
            TabularStatusValue(text: text, prototype: "May 31")
        }
    }
}

/// Tabular figures plus a hidden prototype string keep live values from
/// resizing the capsule.
private struct TabularStatusValue: View {
    let text: String
    let prototype: String

    var body: some View {
        ZStack(alignment: .leading) {
            Text(prototype)
                .hidden()
            Text(text)
        }
        .monospacedDigit()
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }
}
