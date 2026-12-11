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

/// View toggles that show a macOS checkmark when on (HIG).
enum MacViewMenuCheckmarks {
    static func state(for command: ChromeCommand) -> NSControl.StateValue {
        ChromeToolbarMenus.isChecked(command) ? .on : .off
    }
}

/// Mac names for the shared menu rows and contents.
typealias MacMenuEntry = ChromeMenuEntry
typealias MacChromeMenus = ChromeToolbarMenus

extension ChromeKeyModifiers {
    var eventFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if contains(.command) { flags.insert(.command) }
        if contains(.shift) { flags.insert(.shift) }
        if contains(.option) { flags.insert(.option) }
        if contains(.control) { flags.insert(.control) }
        return flags
    }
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
        widx.opensMenu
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
            add(ChromeToolbarMenus.fileHead)
            // Mac-only: inline (not nested submenu) so it always appears in
            // toolbar File popUp — nested submenus were missing under popUp.
            menu.addItem(.separator())
            addToolbarIconsSection(to: menu)
            add([.separator] + ChromeToolbarMenus.fileTail)
        default:
            add(widx.menuEntries)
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
