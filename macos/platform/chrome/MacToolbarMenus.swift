/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Mac toolbar pop-up menus and the menu bar's matching sections. Every row
 * sends a shared `ChromeCommand` (shared/ChromeKit/ChromeAction.swift), routed
 * by the C++ chrome core; no TopToolbar widget or dropdown indices.
 *****************************************************************************/

import AppKit

@_silgen_name("OpenRCT2ChromeViewToggleIsOn")
func OpenRCT2ChromeViewToggleIsOn(_ code: Int32) -> Bool

/// View toggles that show a macOS checkmark when on (HIG).
enum MacViewMenuCheckmarks {
    static let toggles: Set<ChromeAction> = [
        .viewUnderground, .viewTransparentWater, .viewHideBase, .viewHideVertical,
        .viewSeeThroughRides, .viewHideVehicles, .viewHideVegetation, .viewSeeThroughScenery,
        .viewHidePaths, .viewHideSupports, .viewGuests, .viewStaff,
        .viewLandHeights, .viewTrackHeights, .viewPathHeights, .viewClipToggle, .viewPathIssues,
    ]

    static func state(for command: ChromeCommand) -> NSControl.StateValue {
        guard toggles.contains(command.action) else { return .off }
        return OpenRCT2ChromeViewToggleIsOn(command.action.rawValue) ? .on : .off
    }
}

/// One row of a Mac chrome menu: a command with its title and optional menu
/// bar key equivalent, or a separator.
enum MacMenuEntry {
    case command(String, ChromeCommand, key: String = "", flags: NSEvent.ModifierFlags = [.command])
    case separator

    static func item(
        _ title: String, _ action: ChromeAction, extra: Int32 = 0, key: String = "",
        flags: NSEvent.ModifierFlags = [.command]
    ) -> MacMenuEntry {
        .command(title, ChromeCommand(action, extra: extra), key: key, flags: flags)
    }
}

/// Menu contents shared by the toolbar pop-ups and the menu bar.
enum MacChromeMenus {
    static let file: [MacMenuEntry] = [
        .item("New Game", .newGame, key: "n"),
        .item("Load Game…", .loadGamePrompt, key: "o"),
        .separator,
        .item("Save Game", .saveGame, key: "s"),
        .item("Save Game As…", .loadSave, key: "s", flags: [.command, .shift]),
        .separator,
        // Engine defaults: CTRL+S screenshot / CTRL+SHIFT+S giant (⌘S is Save).
        .item("Screenshot", .screenshot, key: "s", flags: [.control]),
        .item("Giant Screenshot", .giantScreenshot, key: "s", flags: [.control, .shift]),
    ]

    static let speed: [MacMenuEntry] = [
        .item("Normal Speed", .gameSpeed, extra: 1),
        .item("Quick Speed", .gameSpeed, extra: 2),
        .item("Fast Speed", .gameSpeed, extra: 3),
        .item("Turbo Speed", .gameSpeed, extra: 4),
        .separator,
        .item("Hyper Speed", .gameSpeed, extra: 8),
    ]

    static let viewToggles: [MacMenuEntry] = [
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

    static let map: [MacMenuEntry] = [
        .item("Show Map", .map),
        .item("Extra Viewport", .extraViewport),
    ]

    static let cheats: [MacMenuEntry] = [
        .item("Cheats…", .cheats, key: "c", flags: [.command, .option]),
        .item("Tile Inspector…", .tileInspector),
        .item("Object Selection…", .objectSelection),
        .item("Inventions List…", .inventionList),
        .item("Scenario Options…", .scenarioOptions),
        .separator,
        .item("Enable Sandbox Mode", .cheatSandboxMode),
        .item("Disable Clearance Checks", .cheatDisableClearance),
        .item("Disable Support Limits", .cheatDisableSupportLimits),
    ]

    static let debug: [MacMenuEntry] = [
        .item("Console", .console),
        .item("Debug Paint", .debugPaint),
    ]

    static let network: [MacMenuEntry] = [
        .item("Multiplayer…", .network),
        .item("Reconnect", .network, extra: 1),
    ]
}

enum MacToolbarIconMode: String {
    case systemSF = "sf"
    case nativeInGame = "native"

    static let defaultsKey = "openrct2.mac.glass.iconMode"

    static var current: MacToolbarIconMode {
        get {
            let raw = UserDefaults.standard.string(forKey: defaultsKey) ?? MacToolbarIconMode.nativeInGame.rawValue
            return MacToolbarIconMode(rawValue: raw) ?? .nativeInGame
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey)
        }
    }
}

@MainActor
enum MacToolbarMenus {
    /// Dropdown-bearing classic widgets — show NSMenu instead of a primary shortcut.
    static func isMenuWidget(_ widx: MacToolbarWIDX) -> Bool {
        switch widx {
        case .fileMenu, .fastForward, .viewMenu, .map, .cheats, .debug, .network:
            return true
        default:
            return false
        }
    }

    static func popUp(
        for widx: MacToolbarWIDX,
        relativeTo view: NSView?,
        onSelect: @escaping (ChromeCommand) -> Void
    ) {
        let menu = buildMenu(for: widx, onSelect: onSelect)
        if let view {
            let point = NSPoint(x: 0, y: view.bounds.height)
            menu.popUp(positioning: nil, at: point, in: view)
        } else if let event = NSApp.currentEvent {
            NSMenu.popUpContextMenu(menu, with: event, for: NSApp.keyWindow?.contentView ?? NSView())
        }
    }

    private static func buildMenu(for widx: MacToolbarWIDX, onSelect: @escaping (ChromeCommand) -> Void) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        MenuTarget.shared.handler = onSelect

        func add(_ entries: [MacMenuEntry]) {
            for entry in entries {
                switch entry {
                case .separator:
                    menu.addItem(.separator())
                case let .command(title, command, _, _):
                    // Pop-ups show no key equivalents; the menu bar owns them.
                    let it = NSMenuItem(title: title, action: #selector(MenuTarget.selected(_:)), keyEquivalent: "")
                    it.isEnabled = true
                    it.state = MacViewMenuCheckmarks.state(for: command)
                    it.representedObject = command
                    it.target = MenuTarget.shared
                    menu.addItem(it)
                }
            }
        }

        switch widx {
        case .fileMenu:
            add(MacChromeMenus.file)
            add([
                .separator,
                .item("About OpenRCT2", .about),
                .item("File Bug on GitHub", .fileBugReport),
                .item("Options…", .options),
            ])
            // Mac-only: inline (not nested submenu) so it always appears in
            // toolbar File popUp — nested submenus were missing under popUp.
            menu.addItem(.separator())
            addToolbarIconsSection(to: menu)
            add([
                .separator,
                .item("Quit to Menu", .quitToMenu),
                .item("Exit OpenRCT2", .exitGame),
            ])
        case .fastForward:
            add(MacChromeMenus.speed)
        case .viewMenu:
            add(MacChromeMenus.viewToggles)
        case .map:
            add(MacChromeMenus.map)
        case .cheats:
            add(MacChromeMenus.cheats)
        case .debug:
            add(MacChromeMenus.debug)
        case .network:
            add(MacChromeMenus.network)
        default:
            break
        }

        return menu
    }

    /// Mac-only icon mode toggle. Kept as top-level File items (section header +
    /// radio rows) because nested `NSMenu` submenus do not reliably appear when
    /// the File menu is shown via `NSMenu.popUp(positioning:at:in:)`.
    private static func addToolbarIconsSection(to menu: NSMenu) {
        if #available(macOS 14.0, *) {
            menu.addItem(.sectionHeader(title: "Toolbar Icons"))
        } else {
            let header = NSMenuItem(title: "Toolbar Icons", action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
        }

        let sf = NSMenuItem(
            title: "SF Symbols",
            action: #selector(MenuTarget.setSFIcons(_:)),
            keyEquivalent: ""
        )
        sf.target = MenuTarget.shared
        sf.isEnabled = true
        sf.state = MacToolbarIconMode.current == .systemSF ? .on : .off
        menu.addItem(sf)

        let native = NSMenuItem(
            title: "In-game Icons",
            action: #selector(MenuTarget.setNativeIcons(_:)),
            keyEquivalent: ""
        )
        native.target = MenuTarget.shared
        native.isEnabled = true
        native.state = MacToolbarIconMode.current == .nativeInGame ? .on : .off
        menu.addItem(native)
    }
}

@MainActor
final class MenuTarget: NSObject {
    static let shared = MenuTarget()
    var handler: ((ChromeCommand) -> Void)?
    var onIconModeChanged: (() -> Void)?

    @objc func selected(_ sender: NSMenuItem) {
        guard let command = sender.representedObject as? ChromeCommand else { return }
        handler?(command)
    }

    @objc func setSFIcons(_ sender: NSMenuItem) {
        MacToolbarIconMode.current = .systemSF
        onIconModeChanged?()
    }

    @objc func setNativeIcons(_ sender: NSMenuItem) {
        MacToolbarIconMode.current = .nativeInGame
        onIconModeChanged?()
    }
}
