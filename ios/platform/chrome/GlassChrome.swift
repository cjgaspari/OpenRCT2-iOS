/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// Tap-to-open `Menu` (not a long-press `contextMenu`). Label shows play/pause
/// plus the current speed, matching a compact pull-down control.
struct PauseSpeedMenu: View {
    var model: ParkChromeModel
    var usesOwnGlass = true
    @State private var frozenSpeed: UInt8?

    var body: some View {
        Menu {
            PauseSpeedMenuItems(model: model)
                .onDisappear { frozenSpeed = nil }
        } label: {
            PauseControlLabel(model: model, frozenSpeed: frozenSpeed)
        }
        .modifier(PlaybackMenuChrome(usesOwnGlass: usesOwnGlass))
        .fixedSize()
        .transaction { $0.animation = nil }
        .simultaneousGesture(TapGesture().onEnded {
            frozenSpeed = model.speed
        })
        .accessibilityLabel("Pause, speed, and more")
        .accessibilityHint("Opens pause, speed, and more")
        .accessibilityIdentifier("openrct2.touch.playbackMenu")
    }
}

/// Lives outside the `Menu` container so the menu itself does not observe speed.
private struct PauseControlLabel: View {
    var model: ParkChromeModel
    var frozenSpeed: UInt8?
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        let speed = frozenSpeed ?? model.speed
        Group {
            if model.isPaused {
                Image(systemName: "play.fill")
            } else if speed > 1 {
                Text("\(max(1, Int(speed)))x")
                    .monospacedDigit()
            } else {
                Image(systemName: "pause.fill")
            }
        }
        .font(.caption.weight(.semibold))
        .padding(glass.capsulePadding)
        .frame(minWidth: 32)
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

/// Status on the leading edge and pause on the trailing edge, each in its own
/// glass capsule. Used by the SwiftUI preview tree; the live overlay pins the
/// two controls with Auto Layout so they stay apart across rotations.
struct TopChromeBar: View {
    var model: ParkChromeModel

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            StatusMenu(model: model)
            Spacer(minLength: 8)
            PauseSpeedMenu(model: model)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("openrct2.touch.topChrome")
    }
}

/// View and rotate share one Liquid Glass capsule on the lead thumb.
/// Portrait (regular height) stacks View over rotate; compact-height landscape
/// lays them out horizontally so both stay reachable on a short screen.
struct ViewRotateCluster: View {
    var model: ParkChromeModel
    var forceVertical = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass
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
        !forceVertical && verticalSizeClass == .compact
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
                .glassEffect(glass.glass)
                .glassEffectUnion(id: "viewRotate", namespace: unionNamespace)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

/// Build control on the trailing thumb.
struct BuildCluster: View {
    @Bindable var model: ParkChromeModel
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        Button {
            model.presentBuildTools()
        } label: {
            Image(systemName: ChromeMenuCatalog.buildSheetSymbol)
                .font(.body.weight(.semibold))
                .imageScale(.medium)
                .frame(width: glass.minimumHitTarget, height: glass.minimumHitTarget)
                .contentShape(Circle())
                .glassEffect(glass.primaryActionGlass)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Build")
        .accessibilityHint("Opens ride, scenery, paths, and terrain tools")
        .accessibilityIdentifier("openrct2.touch.buildSheet")
    }
}

/// Tappable park status. Opens a `Menu` (tap, not long-press) with Park windows.
struct StatusMenu: View {
    var model: ParkChromeModel
    var usesOwnGlass = true
    var fillsWidth = false
    @State private var frozenTicker: ParkTickerSnapshot?

    var body: some View {
        Menu {
            StatusMenuItems(model: model)
                .onDisappear { frozenTicker = nil }
        } label: {
            StatusStripLabel(model: model, frozen: frozenTicker)
                .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
        }
        .modifier(PlaybackMenuChrome(usesOwnGlass: usesOwnGlass))
        .fixedSize(horizontal: !fillsWidth, vertical: true)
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

private struct PlaybackMenuChrome: ViewModifier {
    var usesOwnGlass = true

    func body(content: Content) -> some View {
        if usesOwnGlass {
            content
                .menuOrder(.fixed)
                .menuStyle(.button)
                .buttonBorderShape(.capsule)
                .buttonStyle(.glass)
        } else {
            content
                .menuOrder(.fixed)
                .menuStyle(.button)
                .buttonStyle(.plain)
        }
    }
}
