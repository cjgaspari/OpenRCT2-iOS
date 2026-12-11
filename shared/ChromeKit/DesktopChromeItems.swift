/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * The desktop (Mac-style) park chrome: toolbar buttons in classic TopToolbar
 * order, their pop-up menu contents, and the toolbar sprite store. The Mac
 * HUD and the large-screen iPhone/iPad chrome (iPhone Duo inner display,
 * iPad) both use them; every button and menu row sends a `ChromeCommand`.
 *****************************************************************************/

import SwiftUI
#if os(macOS)
import AppKit
typealias ChromePlatformImage = NSImage
#else
import UIKit
typealias ChromePlatformImage = UIImage
#endif

/// Toolbar buttons in classic TopToolbar order. Raw values are stable ids for
/// icon file names and visibility defaults — do not renumber.
enum ChromeToolbarItem: Int32, CaseIterable, Identifiable {
    case pause = 0
    case fileMenu = 1
    case mute = 2
    case zoomOut = 3
    case zoomIn = 4
    case rotateAntiClockwise = 5
    case rotateClockwise = 6
    case viewMenu = 7
    case map = 8
    case land = 9
    case water = 10
    case scenery = 11
    case path = 12
    case constructRide = 13
    case rides = 14
    case park = 15
    case staff = 16
    case guests = 17
    case clearScenery = 18
    case fastForward = 19
    case cheats = 20
    case debug = 21
    case finances = 22
    case research = 23
    case news = 24
    case network = 25
    case chat = 26

    var id: Int32 { rawValue }

    /// The command a plain click sends; nil for buttons that open a menu.
    var command: ChromeCommand? {
        switch self {
        case .pause: return ChromeCommand(.pause)
        case .mute: return ChromeCommand(.toggleMute)
        case .zoomOut: return ChromeCommand(.zoomOut)
        case .zoomIn: return ChromeCommand(.zoomIn)
        case .rotateAntiClockwise: return ChromeCommand(.rotateCCW)
        case .rotateClockwise: return ChromeCommand(.rotateCW)
        case .land: return ChromeCommand(.land)
        case .water: return ChromeCommand(.water)
        case .scenery: return ChromeCommand(.scenery)
        case .path: return ChromeCommand(.footpath)
        case .constructRide: return ChromeCommand(.constructRide)
        case .rides: return ChromeCommand(.rideList)
        case .park: return ChromeCommand(.parkInformation)
        case .staff: return ChromeCommand(.staffList)
        case .guests: return ChromeCommand(.guestList)
        case .clearScenery: return ChromeCommand(.clearScenery)
        case .finances: return ChromeCommand(.finances)
        case .research: return ChromeCommand(.research)
        case .news: return ChromeCommand(.recentNews)
        case .chat: return ChromeCommand(.chat)
        case .fileMenu, .viewMenu, .map, .fastForward, .cheats, .debug, .network: return nil
        }
    }

    /// Buttons that open a menu instead of sending a command.
    var opensMenu: Bool { command == nil }

    /// Classic left group order (`kWidgetOrderLeftGroup`) excluding separator.
    static let playback: [ChromeToolbarItem] = [
        .pause, .fastForward, .fileMenu, .mute, .network, .chat, .cheats, .debug,
    ]
    static let camera: [ChromeToolbarItem] = [
        .zoomOut, .zoomIn, .rotateAntiClockwise, .rotateClockwise, .viewMenu, .map,
    ]

    /// Classic right group order (`kWidgetOrderRightGroup`) excluding separator.
    static let construct: [ChromeToolbarItem] = [
        .clearScenery, .land, .water, .scenery, .path, .constructRide,
    ]
    static let manage: [ChromeToolbarItem] = [
        .finances, .research, .rides, .park, .staff, .guests, .news,
    ]

    /// Options order: left groups then right groups (every glass toolbar icon).
    static var optionsList: [ChromeToolbarItem] {
        playback + camera + construct + manage
    }

    /// The pop-up menu rows for a menu button (platform sections excluded).
    var menuEntries: [ChromeMenuEntry] {
        switch self {
        case .fileMenu: return ChromeToolbarMenus.fileHead
        case .fastForward: return ChromeToolbarMenus.speed
        case .viewMenu: return ChromeToolbarMenus.viewToggles
        case .map: return ChromeToolbarMenus.map
        case .cheats: return ChromeToolbarMenus.cheats
        case .debug: return ChromeToolbarMenus.debug
        case .network: return ChromeToolbarMenus.network
        default: return []
        }
    }

    var help: String {
        switch self {
        case .pause: return "Pause game"
        case .fastForward: return "Game speed"
        case .fileMenu: return "Disc and game options"
        case .mute: return "Mute"
        case .network: return "Multiplayer"
        case .chat: return "Chat"
        case .cheats: return "Cheats"
        case .debug: return "Debug"
        case .zoomOut: return "Zoom out"
        case .zoomIn: return "Zoom in"
        case .rotateAntiClockwise: return "Rotate anti-clockwise"
        case .rotateClockwise: return "Rotate clockwise"
        case .viewMenu: return "View options"
        case .map: return "Show map"
        case .clearScenery: return "Clear scenery"
        case .land: return "Adjust land"
        case .water: return "Adjust water"
        case .scenery: return "Place scenery"
        case .path: return "Build footpath"
        case .constructRide: return "Build ride"
        case .finances: return "Finances"
        case .research: return "Research"
        case .rides: return "Rides in park"
        case .park: return "Park information"
        case .staff: return "Staff"
        case .guests: return "Guests"
        case .news: return "Recent messages"
        }
    }

    /// Prefer g2 in-game PNGs; SF Symbol is fallback only.
    var g2IconName: String? {
        switch self {
        case .mute: return "mute"
        case .fastForward: return "fast_forward"
        case .network: return "multiplayer_toolbar"
        case .chat: return "chat"
        case .cheats: return "cheats"
        case .zoomOut: return "zoom_out"
        case .zoomIn: return "zoom_in"
        case .rotateAntiClockwise: return "rotate_view_anti-clockwise"
        case .viewMenu: return "view"
        case .scenery: return "small_scenery"
        case .path: return "paths"
        case .news: return "news_messages"
        default: return nil
        }
    }

    var sfSymbol: String {
        switch self {
        case .pause: return "pause.fill"
        case .fastForward: return "forward.fill"
        case .fileMenu: return "doc"
        case .mute: return "speaker.wave.2.fill"
        case .network: return "person.3.fill"
        case .chat: return "bubble.left.and.bubble.right.fill"
        case .cheats: return "gift.fill"
        case .debug: return "ladybug.fill"
        case .zoomOut: return "minus.magnifyingglass"
        case .zoomIn: return "plus.magnifyingglass"
        case .rotateAntiClockwise: return "rotate.left"
        case .rotateClockwise: return "rotate.right"
        case .viewMenu: return "eye.fill"
        case .map: return "map.fill"
        case .clearScenery: return "trash"
        case .land: return "square.3.layers.3d.top.filled"
        case .water: return "drop.fill"
        case .scenery: return "leaf.fill"
        case .path: return "figure.walk"
        case .constructRide: return "hammer.fill"
        case .finances: return "banknote"
        case .research: return "flask.fill"
        case .rides: return "ferris.wheel"
        case .park: return "building.2.fill"
        case .staff: return "person.badge.shield.checkmark.fill"
        case .guests: return "person.2.fill"
        case .news: return "newspaper.fill"
        }
    }
}

/// Key equivalent modifiers for a menu row, mapped to each platform's flags.
struct ChromeKeyModifiers: OptionSet, Hashable {
    let rawValue: Int
    static let command = ChromeKeyModifiers(rawValue: 1 << 0)
    static let shift = ChromeKeyModifiers(rawValue: 1 << 1)
    static let option = ChromeKeyModifiers(rawValue: 1 << 2)
    static let control = ChromeKeyModifiers(rawValue: 1 << 3)
}

/// One row of a chrome menu: a command with its title and optional menu bar
/// key equivalent, or a separator.
enum ChromeMenuEntry {
    case command(String, ChromeCommand, key: String = "", modifiers: ChromeKeyModifiers = [.command])
    case separator

    static func item(
        _ title: String, _ action: ChromeAction, extra: Int32 = 0, key: String = "",
        modifiers: ChromeKeyModifiers = [.command]
    ) -> ChromeMenuEntry {
        .command(title, ChromeCommand(action, extra: extra), key: key, modifiers: modifiers)
    }
}

/// Menu contents shared by the toolbar pop-ups (Mac and iOS) and the Mac menu bar.
enum ChromeToolbarMenus {
    static let file: [ChromeMenuEntry] = [
        .item("New Game", .newGame, key: "n"),
        .item("Load Game…", .loadGamePrompt, key: "o"),
        .separator,
        .item("Save Game", .saveGame, key: "s"),
        .item("Save Game As…", .loadSave, key: "s", modifiers: [.command, .shift]),
        .separator,
        // Engine defaults: CTRL+S screenshot / CTRL+SHIFT+S giant (⌘S is Save).
        .item("Screenshot", .screenshot, key: "s", modifiers: [.control]),
        .item("Giant Screenshot", .giantScreenshot, key: "s", modifiers: [.control, .shift]),
    ]

    /// The toolbar File pop-up before any platform section.
    static let fileHead: [ChromeMenuEntry] = file + [
        .separator,
        .item("About OpenRCT2", .about),
        .item("File Bug on GitHub", .fileBugReport),
        .item("Options…", .options),
    ]

    /// The toolbar File pop-up after any platform section.
    static let fileTail: [ChromeMenuEntry] = [
        .item("Quit to Menu", .quitToMenu),
        .item("Exit OpenRCT2", .exitGame),
    ]

    static let speed: [ChromeMenuEntry] = [
        .item("Normal Speed", .gameSpeed, extra: 1),
        .item("Quick Speed", .gameSpeed, extra: 2),
        .item("Fast Speed", .gameSpeed, extra: 3),
        .item("Turbo Speed", .gameSpeed, extra: 4),
        .separator,
        .item("Hyper Speed", .gameSpeed, extra: 8),
    ]

    static let viewToggles: [ChromeMenuEntry] = [
        .item("Underground View", .viewUnderground, extra: ChromeAction.extraXor, key: "1"),
        .item("Transparent Water", .viewTransparentWater, extra: ChromeAction.extraXor, key: "2"),
        .item("Remove Base Land", .viewHideBase, extra: ChromeAction.extraXor),
        .item("Remove Vertical Faces", .viewHideVertical, extra: ChromeAction.extraXor),
        .separator,
        .item("See-through Rides", .viewSeeThroughRides, extra: ChromeAction.extraXor, key: "3"),
        .item("See-through Vehicles", .viewHideVehicles, extra: ChromeAction.extraXor),
        .item("See-through Vegetation", .viewHideVegetation, extra: ChromeAction.extraXor),
        .item("See-through Scenery", .viewSeeThroughScenery, extra: ChromeAction.extraXor, key: "4"),
        .item("See-through Paths", .viewHidePaths, extra: ChromeAction.extraXor),
        .item("See-through Supports", .viewHideSupports, extra: ChromeAction.extraXor, key: "5"),
        // Engine flags hide guests/staff; the toolbar labels them "See-through".
        .item("See-through Guests", .viewGuests, extra: ChromeAction.extraXor, key: "6"),
        .item("See-through Staff", .viewStaff, extra: ChromeAction.extraXor),
        .separator,
        .item("Height Marks on Land", .viewLandHeights, extra: ChromeAction.extraXor, key: "8"),
        .item("Height Marks on Tracks", .viewTrackHeights, extra: ChromeAction.extraXor, key: "9"),
        .item("Height Marks on Paths", .viewPathHeights, extra: ChromeAction.extraXor, key: "0"),
        .separator,
        .item("View Clipping…", .viewClipToggle),
        .item("Highlight Path Issues", .viewPathIssues, extra: ChromeAction.extraXor),
        .separator,
        .item("Transparency Options…", .transparency, key: "t"),
    ]

    static let map: [ChromeMenuEntry] = [
        .item("Show Map", .map),
        .item("Extra Viewport", .extraViewport),
    ]

    static let cheats: [ChromeMenuEntry] = [
        .item("Cheats…", .cheats, key: "c", modifiers: [.command, .option]),
        .item("Tile Inspector…", .tileInspector),
        .item("Object Selection…", .objectSelection),
        .item("Inventions List…", .inventionList),
        .item("Scenario Options…", .scenarioOptions),
        .separator,
        .item("Enable Sandbox Mode", .cheatSandboxMode),
        .item("Disable Clearance Checks", .cheatDisableClearance),
        .item("Disable Support Limits", .cheatDisableSupportLimits),
    ]

    static let debug: [ChromeMenuEntry] = [
        .item("Console", .console),
        .item("Debug Paint", .debugPaint),
    ]

    static let network: [ChromeMenuEntry] = [
        .item("Multiplayer…", .network),
        .item("Reconnect", .network, extra: 1),
    ]

    /// View toggles that show a checkmark when on (HIG).
    static let checkmarkToggles: Set<ChromeAction> = [
        .viewUnderground, .viewTransparentWater, .viewHideBase, .viewHideVertical,
        .viewSeeThroughRides, .viewHideVehicles, .viewHideVegetation, .viewSeeThroughScenery,
        .viewHidePaths, .viewHideSupports, .viewGuests, .viewStaff,
        .viewLandHeights, .viewTrackHeights, .viewPathHeights, .viewClipToggle, .viewPathIssues,
    ]

    /// Whether a menu row shows a checkmark, from the shared C++ view-toggle state.
    static func isChecked(_ command: ChromeCommand) -> Bool {
        guard checkmarkToggles.contains(command.action) else {
            return false
        }
        return OpenRCT2ChromeViewToggleIsOn(command.action.rawValue)
    }
}

@_silgen_name("OpenRCT2ChromeViewToggleIsOn")
func OpenRCT2ChromeViewToggleIsOn(_ code: Int32) -> Bool

/// Loads cleaned toolbar sprites / g2 icons from directories the platform sets.
enum ChromeToolbarIconStore {
    static var iconDirectory: URL?
    static var cleanedSpriteDirectory: URL?

    static func image(named name: String) -> ChromePlatformImage? {
        if let cleaned = cleanedSpriteDirectory,
           let img = ChromePlatformImage(contentsOfFile: cleaned.appendingPathComponent("\(name).png").path) {
            return img
        }
        guard let dir = iconDirectory else { return nil }
        return ChromePlatformImage(contentsOfFile: dir.appendingPathComponent("\(name).png").path)
    }

    /// Prefer WIDX-named cleaned sprite, then g2 alias.
    static func image(for item: ChromeToolbarItem, muted: Bool) -> ChromePlatformImage? {
        if item == .mute {
            if muted, let u = image(named: "unmute") ?? image(named: "widx_mute_off") { return u }
            if let m = image(named: "mute") ?? image(named: "widx_mute") { return m }
        }
        if let named = image(named: "widx_\(item.rawValue)") { return named }
        if let g2 = item.g2IconName, let img = image(named: g2) { return img }
        return nil
    }
}

extension Image {
    init(chromePlatformImage image: ChromePlatformImage) {
        #if os(macOS)
        self.init(nsImage: image)
        #else
        self.init(uiImage: image)
        #endif
    }
}

/// Plate tints for the desktop chrome groups and status panels.
enum GlassChrome {
    static let session = Color.blue
    /// Primary-action tint from the shared ChromeKit glass tokens.
    static let construct = ChromeGlassTokens.standard.primaryActionTint
    static let manage = Color.purple
    static let money = Color.green
    static let weather = Color.cyan
    static let clearDimming = Color.black.opacity(0.28)

    static func clearPlate(tint: Color, opacity: Double) -> Glass {
        .clear.tint(tint.opacity(opacity))
    }

    static func statusPlate(tint: Color, opacity: Double) -> Glass {
        .regular.tint(tint.opacity(opacity))
    }

    /// Soft group icon color — readable in light and dark, not neon.
    static func iconForeground(_ tint: Color?, scheme: ColorScheme = .dark) -> Color {
        guard let tint else {
            return scheme == .dark ? Color.white.opacity(0.92) : Color.primary.opacity(0.85)
        }
        // Slightly stronger in dark so hue reads on clear glass; softer in light.
        return tint.opacity(scheme == .dark ? 0.82 : 0.70)
    }
}
