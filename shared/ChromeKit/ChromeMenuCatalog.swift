/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// One semantic chrome command: a stable id, user-facing title/subtitle,
/// SF Symbols, and the `ChromeAction` code it sends. The same entries feed the
/// iPhone/iPad menus and sheets, and are shaped so the Mac toolbar menus and
/// menu bar can adopt them (see `macLegacy` and `shortcut`).
struct ChromeMenuItem: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let fallbackImage: String
    let action: ChromeAction

    /// Mac menu bar key equivalent, if the command has one.
    var shortcut: KeyboardShortcut? {
        ChromeMenuCatalog.shortcuts[id]
    }

    /// Transitional: the TopToolbar WIDX/DDIDX pair the Mac chrome sends today
    /// for this command. Removed once the Mac routes semantic `ChromeAction`
    /// codes (shared-chrome step 2).
    var macLegacy: MacLegacyChromeCommand? {
        ChromeMenuCatalog.macLegacyCommands[id]
    }
}

/// A TopToolbar widget index plus optional dropdown index, as sent by the Mac
/// toolbar menus and menu bar before they move to `ChromeAction` codes.
struct MacLegacyChromeCommand: Equatable {
    let widx: Int32
    var ddidx: Int32 = 0
}

/// A titled group of catalog entries (one menu or menu section).
struct ChromeMenuSection: Identifiable {
    let id: String
    let title: String
    let items: [ChromeMenuItem]
}

enum ChromeMenuCatalog {
    static let build: [ChromeMenuItem] = [
        .init(
            id: "ride", title: "Build ride", subtitle: "New transport, thrill, gentle, shops",
            systemImage: "car.fill", fallbackImage: "car", action: .constructRide),
        .init(
            id: "scenery", title: "Trees & scenery", subtitle: "Gardens, theming, walls",
            systemImage: "tree.fill", fallbackImage: "leaf.fill", action: .scenery),
        .init(
            id: "paths", title: "Paths", subtitle: "Footpaths, queues, additions",
            systemImage: "point.bottomleft.forward.to.point.topright.scurvepath",
            fallbackImage: "road.lanes", action: .footpath),
        .init(
            id: "land", title: "Land", subtitle: "Raise, lower, and smooth terrain",
            systemImage: "mountain.2.fill", fallbackImage: "triangle.fill", action: .land),
        .init(
            id: "water", title: "Water", subtitle: "Lakes and rivers",
            systemImage: "drop.fill", fallbackImage: "drop", action: .water),
        .init(
            id: "clear", title: "Clear scenery", subtitle: "Remove scenery in a brush",
            systemImage: "eraser", fallbackImage: "xmark.circle", action: .clearScenery),
        .init(
            id: "rides", title: "Ride list", subtitle: "Inspect and manage existing rides",
            systemImage: "tram.fill", fallbackImage: "bus.fill", action: .rideList),
    ]

    static let park: [ChromeMenuItem] = [
        .init(
            id: "park", title: "Park info", subtitle: "Name, entrance, awards",
            systemImage: "flag.fill", fallbackImage: "flag", action: .parkInformation),
        .init(
            id: "staff", title: "Staff", subtitle: "Handymen, mechanics, security, entertainers",
            systemImage: "person.badge.shield.checkmark.fill", fallbackImage: "person.fill",
            action: .staffList),
        .init(
            id: "guests", title: "Guests", subtitle: "Thoughts, happiness, and inventory",
            systemImage: "person.3.fill", fallbackImage: "person.2.fill", action: .guestList),
        .init(
            id: "finances", title: "Finances", subtitle: "Cash, loans, and graphs",
            systemImage: "dollarsign.circle.fill", fallbackImage: "creditcard", action: .finances),
        .init(
            id: "research", title: "Research", subtitle: "Funding and invention order",
            systemImage: "flask.fill", fallbackImage: "chart.bar.fill", action: .research),
        .init(
            id: "news", title: "Messages", subtitle: "Park news and objectives",
            systemImage: "newspaper.fill", fallbackImage: "envelope.fill", action: .recentNews),
    ]

    static let view: [ChromeMenuItem] = [
        .init(
            id: "map", title: "Map", subtitle: "Overview of the whole park",
            systemImage: "map.fill", fallbackImage: "map", action: .map),
        .init(
            id: "viewOptions", title: "View options", subtitle: "See-through rides, underground, heights",
            systemImage: "eye.fill", fallbackImage: "eye", action: .transparency),
        .init(
            id: "viewport", title: "Extra viewport", subtitle: "A second camera on the park",
            systemImage: "rectangle.split.2x1.fill", fallbackImage: "rectangle.split.2x1",
            action: .extraViewport),
        .init(
            id: "clip", title: "View clipping", subtitle: "Cut the world on a plane",
            systemImage: "square.dashed", fallbackImage: "square", action: .viewClipping),
        .init(
            id: "transparency", title: "Transparency", subtitle: "Fade scenery and supports",
            systemImage: "circle.lefthalf.filled", fallbackImage: "circle", action: .transparency),
    ]

    static let more: [ChromeMenuItem] = [
        .init(
            id: "save", title: "Save game", subtitle: "Write the park to a file",
            systemImage: "square.and.arrow.down", fallbackImage: "square.and.arrow.up",
            action: .loadSave),
        .init(
            id: "load", title: "Load game", subtitle: "Open a saved park",
            systemImage: "square.and.arrow.up", fallbackImage: "tray.and.arrow.up",
            action: .loadGame),
        .init(
            id: "options", title: "Options", subtitle: "Audio, display, and controls",
            systemImage: "gearshape.fill", fallbackImage: "gear", action: .options),
        .init(
            id: "cheats", title: "Cheats", subtitle: "Sandbox, clearance, and debug",
            systemImage: "wand.and.stars", fallbackImage: "sparkles", action: .cheats),
        .init(
            id: "inspector", title: "Tile inspector", subtitle: "Power-user map cell editor",
            systemImage: "square.grid.3x3.fill", fallbackImage: "square.grid.3x3",
            action: .tileInspector),
        .init(
            id: "about", title: "About", subtitle: "OpenRCT2 credits and version",
            systemImage: "info.circle.fill", fallbackImage: "info.circle", action: .about),
        .init(
            id: "quit", title: "Quit to menu", subtitle: "Return to the title screen",
            systemImage: "rectangle.portrait.and.arrow.right",
            fallbackImage: "arrow.uturn.left", action: .quitToMenu),
    ]

    static let viewWindows: [ChromeMenuItem] = view.filter { $0.id != "viewOptions" }
    static let fileAndSettings: [ChromeMenuItem] = more.filter { $0.action != .quitToMenu }
    static let quitToMenu: ChromeMenuItem = more.first { $0.action == .quitToMenu }
        ?? more[more.count - 1]

    static let viewToggles: [ChromeMenuItem] = [
        .init(
            id: "underground", title: "Underground", subtitle: "Look inside from below ground",
            systemImage: "eye.fill", fallbackImage: "eye", action: .viewUnderground),
        .init(
            id: "seeThroughRides", title: "See-through rides", subtitle: "Ghost ride tracks and stations",
            systemImage: "tram.fill", fallbackImage: "tram", action: .viewSeeThroughRides),
        .init(
            id: "seeThroughScenery", title: "See-through scenery", subtitle: "Ghost scenery and theming",
            systemImage: "tree.fill", fallbackImage: "leaf.fill", action: .viewSeeThroughScenery),
        .init(
            id: "showGuests", title: "Guests", subtitle: "Show or hide guests",
            systemImage: "person.3.fill", fallbackImage: "person.fill", action: .viewGuests),
        .init(
            id: "showStaff", title: "Staff", subtitle: "Show or hide staff",
            systemImage: "person.fill", fallbackImage: "person", action: .viewStaff),
        .init(
            id: "pathIssues", title: "Path issues", subtitle: "Highlight broken or blocked paths",
            systemImage: "exclamationmark.triangle.fill", fallbackImage: "exclamationmark.triangle",
            action: .viewPathIssues),
        .init(
            id: "heightMarks", title: "Height marks", subtitle: "Land, track, and path heights",
            systemImage: "ruler.fill", fallbackImage: "ruler", action: .viewHeightMarks),
    ]

    static let playback: [ChromeMenuItem] = [
        .init(
            id: "pause", title: "Pause", subtitle: "Pause or resume the park",
            systemImage: "pause.fill", fallbackImage: "pause", action: .pause),
        .init(
            id: "speed", title: "Game speed", subtitle: "Normal, quick, fast, turbo",
            systemImage: "forward.fill", fallbackImage: "forward", action: .gameSpeed),
    ]

    static let camera: [ChromeMenuItem] = [
        .init(
            id: "zoomIn", title: "Zoom in", subtitle: "Move the camera closer",
            systemImage: "plus.magnifyingglass", fallbackImage: "plus", action: .zoomIn),
        .init(
            id: "zoomOut", title: "Zoom out", subtitle: "Move the camera away",
            systemImage: "minus.magnifyingglass", fallbackImage: "minus", action: .zoomOut),
        .init(
            id: "rotate", title: "Rotate view", subtitle: "Turn the park 90 degrees",
            systemImage: rotateViewSymbol, fallbackImage: rotateViewFallbackSymbol,
            action: .rotateCW),
    ]

    /// Every menu group, in menu-bar order, for surfaces that build whole menus.
    static let sections: [ChromeMenuSection] = [
        .init(id: "playback", title: "Playback", items: playback),
        .init(id: "camera", title: "Camera", items: camera),
        .init(id: "build", title: "Build", items: build),
        .init(id: "park", title: "Park", items: park),
        .init(id: "view", title: "View", items: view),
        .init(id: "viewToggles", title: "View Options", items: viewToggles),
        .init(id: "more", title: "More", items: more),
    ]

    static func item(id: String) -> ChromeMenuItem? {
        for section in sections {
            if let match = section.items.first(where: { $0.id == id }) {
                return match
            }
        }
        return nil
    }

    /// Mac menu bar key equivalents, keyed by item id (from MacMenuBar.swift).
    static let shortcuts: [String: KeyboardShortcut] = [
        "save": KeyboardShortcut("s", modifiers: .command),
        "load": KeyboardShortcut("o", modifiers: .command),
        "options": KeyboardShortcut(",", modifiers: .command),
        "zoomIn": KeyboardShortcut("=", modifiers: .command),
        "zoomOut": KeyboardShortcut("-", modifiers: .command),
        "finances": KeyboardShortcut("f", modifiers: .command),
        "research": KeyboardShortcut("d", modifiers: .command),
        "rides": KeyboardShortcut("r", modifiers: .command),
        "park": KeyboardShortcut("p", modifiers: .command),
        "staff": KeyboardShortcut("s", modifiers: [.command, .option]),
        "guests": KeyboardShortcut("g", modifiers: .command),
        "news": KeyboardShortcut("m", modifiers: [.command, .option]),
        "cheats": KeyboardShortcut("c", modifiers: [.command, .option]),
        "transparency": KeyboardShortcut("t", modifiers: .command),
        "underground": KeyboardShortcut("1", modifiers: .command),
        "seeThroughRides": KeyboardShortcut("3", modifiers: .command),
        "seeThroughScenery": KeyboardShortcut("4", modifiers: .command),
        "showGuests": KeyboardShortcut("6", modifiers: .command),
    ]

    /// TopToolbar WIDX (`WindowTopToolbarWidgetIdx`) / DDIDX pairs the Mac sends
    /// today, keyed by item id. `heightMarks` and `viewOptions` have no single
    /// legacy equivalent (the Mac splits height marks into three toggles).
    static let macLegacyCommands: [String: MacLegacyChromeCommand] = [
        "pause": .init(widx: 0),
        "speed": .init(widx: 19),
        "zoomOut": .init(widx: 3),
        "zoomIn": .init(widx: 4),
        "rotate": .init(widx: 6),
        "land": .init(widx: 9),
        "water": .init(widx: 10),
        "scenery": .init(widx: 11),
        "paths": .init(widx: 12),
        "ride": .init(widx: 13),
        "rides": .init(widx: 14),
        "park": .init(widx: 15),
        "staff": .init(widx: 16),
        "guests": .init(widx: 17),
        "clear": .init(widx: 18),
        "finances": .init(widx: 22),
        "research": .init(widx: 23),
        "news": .init(widx: 24),
        "map": .init(widx: 8, ddidx: 0),
        "viewport": .init(widx: 8, ddidx: 1),
        "clip": .init(widx: 7, ddidx: 18),
        "transparency": .init(widx: 7, ddidx: 21),
        "underground": .init(widx: 7, ddidx: 0),
        "seeThroughRides": .init(widx: 7, ddidx: 5),
        "seeThroughScenery": .init(widx: 7, ddidx: 8),
        "showGuests": .init(widx: 7, ddidx: 11),
        "showStaff": .init(widx: 7, ddidx: 12),
        "pathIssues": .init(widx: 7, ddidx: 19),
        "load": .init(widx: 1, ddidx: 1),
        "save": .init(widx: 1, ddidx: 3),
        "about": .init(widx: 1, ddidx: 9),
        "options": .init(widx: 1, ddidx: 12),
        "quit": .init(widx: 1, ddidx: 14),
        "cheats": .init(widx: 20, ddidx: 0),
        "inspector": .init(widx: 20, ddidx: 1),
    ]

    static let constructRideSymbol = "car.fill"
    static let buildSheetSymbol = "hammer.fill"
    static let viewSheetSymbol = "map.fill"
    /// Rotate the isometric viewport 90°. Prefer this over `camera.rotate`.
    static let rotateViewSymbol = "arrow.trianglehead.clockwise.rotate.90"
    static let rotateViewFallbackSymbol = "arrow.triangle.2.circlepath"
}
