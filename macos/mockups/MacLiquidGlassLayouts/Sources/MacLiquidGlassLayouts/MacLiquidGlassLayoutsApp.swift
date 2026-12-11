/*****************************************************************************
 * Research mockup — TopToolbar 1:1 in macOS window titlebar chrome.
 * Branch: research/mac-titlebar-chrome (parallel to Option 1 overlay).
 *
 * Inventory order matches TopToolbar.cpp kWidgetOrderLeftGroup /
 * kWidgetOrderRightGroup. Do not invent or reorder.
 *
 * Placement: native window titlebar toolbar (where the 1|2|3 picker lived).
 * Glass language: Option 1 layered capsules via GlassEffectContainer +
 * glassEffectUnion inside ToolbarItems (system shared background hidden).
 * Park name = window navigationTitle.
 *****************************************************************************/

import AppKit
import SwiftUI

@main
struct MacLiquidGlassLayoutsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .defaultSize(width: 1480, height: 880)
        .windowToolbarStyle(.unified)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        // Do not steal focus aggressively — Option 1 openrct2 may be visible.
        NSApp.activate(ignoringOtherApps: false)
        positionWindowAwayFromCenter()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    /// Keep the experiment window modest and offset so screenshots don't blanket Option 1.
    private func positionWindowAwayFromCenter() {
        DispatchQueue.main.async {
            guard let window = NSApp.windows.first(where: { $0.isVisible }) ?? NSApp.windows.first else {
                return
            }
            let screen = window.screen ?? NSScreen.main
            let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1600, height: 1000)
            let width: CGFloat = 1480
            let height: CGFloat = 880
            let x = visible.minX + 24
            let y = visible.minY + 24
            window.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
        }
    }
}

// MARK: - Tool catalog (exact TopToolbar inventory — do not reorder)

struct ToolItem: Identifiable {
    let id: String
    let symbol: String
    let help: String
}

enum DesktopTools {
    /// kWidgetOrderLeftGroup items 1–8
    static let playback: [ToolItem] = [
        .init(id: "pause", symbol: "pause.fill", help: "Pause game"),
        .init(id: "speed", symbol: "forward.fill", help: "Game speed"),
        .init(id: "file", symbol: "doc", help: "Disc and game options"),
        .init(id: "mute", symbol: "speaker.wave.2.fill", help: "Mute"),
        .init(id: "network", symbol: "person.3.fill", help: "Multiplayer"),
        .init(id: "chat", symbol: "bubble.left.and.bubble.right.fill", help: "Chat"),
        .init(id: "cheats", symbol: "gift.fill", help: "Cheats"),
        .init(id: "debug", symbol: "ladybug.fill", help: "Debug"),
    ]

    /// kWidgetOrderLeftGroup items 9–14
    static let camera: [ToolItem] = [
        .init(id: "zoomOut", symbol: "minus.magnifyingglass", help: "Zoom out"),
        .init(id: "zoomIn", symbol: "plus.magnifyingglass", help: "Zoom in"),
        .init(id: "rotACW", symbol: "rotate.left", help: "Rotate anti-clockwise"),
        .init(id: "rotCW", symbol: "rotate.right", help: "Rotate clockwise"),
        .init(id: "view", symbol: "eye.fill", help: "View options"),
        .init(id: "map", symbol: "map.fill", help: "Show map"),
    ]

    /// kWidgetOrderRightGroup items 1–6
    static let construct: [ToolItem] = [
        .init(id: "clear", symbol: "trash", help: "Clear scenery"),
        .init(id: "land", symbol: "square.3.layers.3d.top.filled", help: "Adjust land"),
        .init(id: "water", symbol: "drop.fill", help: "Adjust water"),
        .init(id: "scenery", symbol: "leaf.fill", help: "Place scenery"),
        .init(id: "path", symbol: "figure.walk", help: "Build footpath"),
        .init(id: "ride", symbol: "hammer.fill", help: "Build ride"),
    ]

    /// kWidgetOrderRightGroup items 7–13
    static let manage: [ToolItem] = [
        .init(id: "finances", symbol: "banknote", help: "Finances"),
        .init(id: "research", symbol: "flask.fill", help: "Research"),
        .init(id: "rides", symbol: "ferris.wheel", help: "Rides in park"),
        .init(id: "park", symbol: "building.2.fill", help: "Park information"),
        .init(id: "staff", symbol: "person.badge.shield.checkmark.fill", help: "Staff"),
        .init(id: "guests", symbol: "person.2.fill", help: "Guests"),
        .init(id: "news", symbol: "newspaper.fill", help: "Recent messages"),
    ]
}

// MARK: - Option 1 glass language (capsules)

enum GlassChrome {
    static let session = Color.blue
    static let construct = Color.orange
    static let manage = Color.purple
    static let money = Color.green
    static let weather = Color.cyan
    static let clearDimming = Color.black.opacity(0.28)

    static func clearPlate(tint: Color, opacity: Double = 0.18) -> Glass {
        .clear.tint(tint.opacity(opacity))
    }

    static func statusPlate(tint: Color, opacity: Double = 0.28) -> Glass {
        .regular.tint(tint.opacity(opacity))
    }
}

/// Horizontal semantic tool group — clear tinted plate + unioned glass buttons.
/// Uniform `.glass` (Construct ride is not prominent — inventory rule).
struct TitlebarGlassGroup: View {
    let items: [ToolItem]
    let unionID: String
    var plateTint: Color = GlassChrome.session
    var plateOpacity: Double = 0.18
    var spacing: CGFloat = 4

    @Namespace private var glassNS

    var body: some View {
        GlassEffectContainer(spacing: spacing + 14) {
            HStack(spacing: spacing) {
                ForEach(items) { item in
                    Button {} label: {
                        Image(systemName: item.symbol)
                    }
                    .help(item.help)
                    .accessibilityLabel(item.help)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.small)
                    .glassEffectUnion(id: unionID, namespace: glassNS)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(GlassChrome.clearDimming, in: Capsule())
            .glassEffect(
                GlassChrome.clearPlate(tint: plateTint, opacity: plateOpacity),
                in: .capsule
            )
        }
    }
}

// MARK: - Root (titlebar chrome + park surface)

struct RootView: View {
    private let parkName = "Frontier Falls"

    var body: some View {
        NavigationStack {
            ZStack {
                parkBackground
                bottomStatus
                    .padding(16)
            }
            .frame(minWidth: 1280, minHeight: 720)
            .navigationTitle(parkName)
            .toolbarRole(.editor)
            .toolbar {
                // Four separate ToolbarItems → four Option-1 capsules in the titlebar.
                ToolbarItem(placement: .navigation) {
                    TitlebarGlassGroup(
                        items: DesktopTools.playback,
                        unionID: "playback",
                        plateTint: GlassChrome.session,
                        plateOpacity: 0.20
                    )
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItem(placement: .navigation) {
                    TitlebarGlassGroup(
                        items: DesktopTools.camera,
                        unionID: "camera",
                        plateTint: GlassChrome.session,
                        plateOpacity: 0.12
                    )
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItem(placement: .primaryAction) {
                    TitlebarGlassGroup(
                        items: DesktopTools.construct,
                        unionID: "construct",
                        plateTint: GlassChrome.construct,
                        plateOpacity: 0.24
                    )
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItem(placement: .primaryAction) {
                    TitlebarGlassGroup(
                        items: DesktopTools.manage,
                        unionID: "manage",
                        plateTint: GlassChrome.manage,
                        plateOpacity: 0.14
                    )
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
    }

    private var bottomStatus: some View {
        VStack {
            Spacer()
            HStack(alignment: .bottom) {
                StatusPanel()
                Spacer()
                DateWeatherPanel()
            }
        }
    }

    private var parkBackground: some View {
        Group {
            if let image = parkNSImage {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .clipped()
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.18, green: 0.42, blue: 0.28),
                        Color(red: 0.10, green: 0.22, blue: 0.18),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var parkNSImage: NSImage? {
        if let url = Bundle.module.url(forResource: "ParkBackground", withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        return Bundle.module.image(forResource: "ParkBackground")
    }
}

// MARK: - Bottom status (ParkInfoPanel / DateInfoPanel stand-ins)

struct StatusPanel: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("$10,000.00", systemImage: "banknote")
            Label("0 guests", systemImage: "person.2.fill")
            Label("Park rating", systemImage: "star.fill")
        }
        .font(.caption.weight(.semibold).monospacedDigit())
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .glassEffect(
            GlassChrome.statusPlate(tint: GlassChrome.money, opacity: 0.32),
            in: .rect(cornerRadius: 14)
        )
    }
}

struct DateWeatherPanel: View {
    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Label("March 4, Year 1", systemImage: "calendar")
            Label("13°C", systemImage: "thermometer.medium")
            Label("Clear", systemImage: "sun.max.fill")
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .glassEffect(
            GlassChrome.statusPlate(tint: GlassChrome.weather, opacity: 0.30),
            in: .rect(cornerRadius: 14)
        )
    }
}
