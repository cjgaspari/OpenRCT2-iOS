/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * First-class macOS menu bar — File / Edit / View / Window / Help.
 * Shares its File / View / Cheats / Debug / Network rows with the toolbar
 * pop-ups (`MacChromeMenus`); every item sends a shared `ChromeCommand`.
 *****************************************************************************/

import AppKit

@MainActor
enum MacMenuBar {
    private static var installed = false
    private static var enabled = true
    private static var actionHandler: ((ChromeCommand) -> Void)?
    private static var savedMainMenu: NSMenu?
    private static var developMenuItem: NSMenuItem?
    private static var prefsObserver: NSObjectProtocol?

    /// The Develop menu (Console, Debug Paint, UI Lab, Glass Style Lab) shows
    /// only while Options → Debugging tools is on.
    static func refreshDevelopMenuVisibility() {
        developMenuItem?.isHidden = !OpenRCT2MacNativeConfigGetBool(MacConfigKey.debuggingTools.rawValue)
    }

    static func setEnabled(_ enabled: Bool) {
        Self.enabled = enabled
        if enabled {
            if let saved = savedMainMenu {
                NSApp.mainMenu = saved
            } else if let handler = actionHandler {
                install(actionHandler: handler)
            }
        } else if let current = NSApp.mainMenu {
            savedMainMenu = current
            // Minimal empty menu — classic engine shortcuts still work via SDL.
            NSApp.mainMenu = NSMenu()
        }
    }

    static func install(actionHandler: @escaping (ChromeCommand) -> Void) {
        Self.actionHandler = actionHandler
        MenuBarTarget.shared.handler = actionHandler

        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }

        let mainMenu = NSMenu()

        // —— OpenRCT2 (app) ——
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu

        appMenu.addItem(command("About OpenRCT2", ChromeCommand(.about)))
        appMenu.addItem(.separator())
        let settings = command("Settings…", ChromeCommand(.options))
        settings.keyEquivalent = ","
        settings.keyEquivalentModifierMask = [.command]
        appMenu.addItem(settings)
        appMenu.addItem(.separator())

        let hide = NSMenuItem(title: "Hide OpenRCT2", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        hide.target = NSApp
        appMenu.addItem(hide)
        let hideOthers = NSMenuItem(
            title: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        hideOthers.target = NSApp
        appMenu.addItem(hideOthers)
        let showAll = NSMenuItem(
            title: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        )
        showAll.target = NSApp
        appMenu.addItem(showAll)
        appMenu.addItem(.separator())
        let quit = command("Quit OpenRCT2", ChromeCommand(.exitGame))
        quit.keyEquivalent = "q"
        quit.keyEquivalentModifierMask = [.command]
        appMenu.addItem(quit)

        // —— File ——
        mainMenu.addItem(submenu("File", items: fileItems()))

        // —— Edit ——
        mainMenu.addItem(submenu("Edit", items: editItems()))

        // —— View ——
        let viewMenuItem = submenu("View", items: viewItems())
        viewMenuItem.submenu?.delegate = ViewMenuBarDelegate.shared
        // Initial checkmarks; delegate rebuilds on every open (HIG).
        if let viewSub = viewMenuItem.submenu {
            ViewMenuBarDelegate.applyCheckmarks(to: viewSub)
        }
        mainMenu.addItem(viewMenuItem)

        // —— Window ——
        let windowMenuItem = submenu("Window", items: windowItems())
        mainMenu.addItem(windowMenuItem)
        NSApp.windowsMenu = windowMenuItem.submenu

        // —— Develop (debugging tools only) ——
        let developMenuItem = submenu("Develop", items: developItems())
        Self.developMenuItem = developMenuItem
        refreshDevelopMenuVisibility()
        mainMenu.addItem(developMenuItem)
        if prefsObserver == nil {
            prefsObserver = NotificationCenter.default.addObserver(
                forName: .openRCT2MacChromePrefsDidChange, object: nil, queue: .main
            ) { _ in
                MainActor.assumeIsolated { MacMenuBar.refreshDevelopMenuVisibility() }
            }
        }

        // —— Help ——
        let helpMenuItem = submenu("Help", items: helpItems())
        mainMenu.addItem(helpMenuItem)
        NSApp.helpMenu = helpMenuItem.submenu

        NSApp.mainMenu = mainMenu
        savedMainMenu = mainMenu
        installed = true
        if !enabled {
            setEnabled(false)
        }
    }

    static func ensureInstalled(actionHandler: @escaping (ChromeCommand) -> Void) {
        if installed {
            Self.actionHandler = actionHandler
            MenuBarTarget.shared.handler = actionHandler
            return
        }
        install(actionHandler: actionHandler)
    }

    // MARK: - Menus

    private static func fileItems() -> [NSMenuItem] {
        var items = entries(MacChromeMenus.file)
        items.append(.separator())
        items.append(contentsOf: toolbarIconsItems())
        items.append(.separator())
        items.append(command("Quit to Menu", ChromeCommand(.quitToMenu)))
        return items
    }

    private static func editItems() -> [NSMenuItem] {
        [
            command("Close Window", ChromeCommand(.closeTopWindow), key: "w"),
            command("Close All Windows", ChromeCommand(.closeAllWindows), key: "w", flags: [.command, .shift]),
            .separator(),
            command("Keyboard Shortcuts…", ChromeCommand(.keyboardShortcuts), key: "/", flags: [.command, .shift]),
        ]
    }

    private static func viewItems() -> [NSMenuItem] {
        var items: [NSMenuItem] = []
        items.append(command("Pause", ChromeCommand(.pause)))
        items.append(submenuItem("Game Speed", children: entries(MacChromeMenus.speed)))
        items.append(command("Mute", ChromeCommand(.toggleMute)))
        items.append(.separator())
        items.append(command("Zoom In", ChromeCommand(.zoomIn), key: "="))
        items.append(command("Zoom Out", ChromeCommand(.zoomOut), key: "-"))
        items.append(command("Rotate Clockwise", ChromeCommand(.rotateCW)))
        items.append(command("Rotate Anti-Clockwise", ChromeCommand(.rotateCCW)))
        items.append(.separator())
        items.append(contentsOf: entries(MacChromeMenus.viewToggles))
        return items
    }

    private static func windowItems() -> [NSMenuItem] {
        var items: [NSMenuItem] = entries(MacChromeMenus.map)
        // ⌘M reserved for standard Minimize below (macOS).
        items.append(.separator())
        items.append(command("Finances", ChromeCommand(.finances), key: "f"))
        items.append(command("Research", ChromeCommand(.research), key: "d"))
        items.append(command("Rides", ChromeCommand(.rideList), key: "r"))
        items.append(command("Park Information", ChromeCommand(.parkInformation), key: "p"))
        items.append(command("Staff", ChromeCommand(.staffList), key: "s", flags: [.command, .option]))
        items.append(command("Guests", ChromeCommand(.guestList), key: "g"))
        items.append(command("Recent Messages", ChromeCommand(.recentNews), key: "m", flags: [.command, .option]))
        items.append(.separator())
        items.append(submenuItem("Tools", children: [
            command("Clear Scenery", ChromeCommand(.clearScenery)),
            command("Adjust Land", ChromeCommand(.land)),
            command("Adjust Water", ChromeCommand(.water)),
            command("Place Scenery", ChromeCommand(.scenery)),
            command("Build Footpath", ChromeCommand(.footpath)),
            command("Build Ride", ChromeCommand(.constructRide)),
        ]))
        items.append(submenuItem("Cheats", children: entries(MacChromeMenus.cheats)))
        items.append(submenuItem("Network", children: entries(MacChromeMenus.network) + [
            command("Chat", ChromeCommand(.chat)),
        ]))
        items.append(.separator())
        let minimize = NSMenuItem(title: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        // First responder / key window — standard macOS ⌘M.
        items.append(minimize)
        return items
    }

    private static func developItems() -> [NSMenuItem] {
        var items = entries(MacChromeMenus.debug)
        items.append(.separator())
        items.append(MenuBarBlockTarget.item("UI Lab…", key: "u", flags: [.command, .option]) { _ = MacUILab.show() })
        items.append(MenuBarBlockTarget.item("Glass Style Lab…", key: "g", flags: [.command, .option]) {
            _ = MacGlassStyleLab.show()
        })
        return items
    }

    private static func helpItems() -> [NSMenuItem] {
        [
            command("Keyboard Shortcuts…", ChromeCommand(.keyboardShortcuts), key: "/", flags: [.command, .shift]),
            .separator(),
            command("File Bug on GitHub", ChromeCommand(.fileBugReport)),
        ]
    }

    private static func entries(_ list: [MacMenuEntry]) -> [NSMenuItem] {
        list.map { entry in
            switch entry {
            case .separator:
                return .separator()
            case let .command(title, cmd, key, modifiers):
                return command(title, cmd, key: key, flags: modifiers.eventFlags)
            }
        }
    }

    private static func toolbarIconsItems() -> [NSMenuItem] {
        var items: [NSMenuItem] = []
        if #available(macOS 14.0, *) {
            items.append(.sectionHeader(title: "Toolbar Icons"))
        } else {
            let header = NSMenuItem(title: "Toolbar Icons", action: nil, keyEquivalent: "")
            header.isEnabled = false
            items.append(header)
        }
        let sf = NSMenuItem(title: "SF Symbols", action: #selector(MenuTarget.setSFIcons(_:)), keyEquivalent: "")
        sf.target = MenuTarget.shared
        sf.state = ChromeToolbarIconMode.current == .systemSF ? .on : .off
        items.append(sf)
        let native = NSMenuItem(title: "In-game Icons", action: #selector(MenuTarget.setNativeIcons(_:)), keyEquivalent: "")
        native.target = MenuTarget.shared
        native.state = ChromeToolbarIconMode.current == .nativeInGame ? .on : .off
        items.append(native)
        return items
    }

    // MARK: - Builders

    private static func submenu(_ title: String, items: [NSMenuItem]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        for child in items {
            menu.addItem(child)
        }
        item.submenu = menu
        return item
    }

    private static func submenuItem(_ title: String, children: [NSMenuItem]) -> NSMenuItem {
        submenu(title, items: children)
    }

    private static func command(
        _ title: String,
        _ cmd: ChromeCommand,
        key: String = "",
        flags: NSEvent.ModifierFlags = [.command]
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(MenuBarTarget.invoke(_:)), keyEquivalent: key)
        item.target = MenuBarTarget.shared
        item.isEnabled = true
        item.representedObject = cmd
        if !key.isEmpty {
            item.keyEquivalentModifierMask = flags
        }
        return item
    }
}

@MainActor
final class MenuBarTarget: NSObject {
    static let shared = MenuBarTarget()
    var handler: ((ChromeCommand) -> Void)?

    @objc func invoke(_ sender: NSMenuItem) {
        guard let cmd = sender.representedObject as? ChromeCommand else { return }
        handler?(cmd)
    }
}

/// Menu bar items that run a Swift closure (Mac-only developer panels).
@MainActor
final class MenuBarBlockTarget: NSObject {
    private let block: () -> Void
    private static var retained: [MenuBarBlockTarget] = []

    private init(_ block: @escaping () -> Void) {
        self.block = block
    }

    @objc func invoke(_ sender: NSMenuItem) {
        block()
    }

    static func item(
        _ title: String, key: String = "", flags: NSEvent.ModifierFlags = [.command],
        _ block: @escaping () -> Void
    ) -> NSMenuItem {
        let target = MenuBarBlockTarget(block)
        retained.append(target)
        let item = NSMenuItem(title: title, action: #selector(invoke(_:)), keyEquivalent: key)
        item.target = target
        item.isEnabled = true
        if !key.isEmpty {
            item.keyEquivalentModifierMask = flags
        }
        return item
    }
}

/// Rebuild View toggle checkmarks when the menu bar View menu opens (Apple HIG).
@MainActor
final class ViewMenuBarDelegate: NSObject, NSMenuDelegate {
    static let shared = ViewMenuBarDelegate()

    func menuNeedsUpdate(_ menu: NSMenu) {
        Self.applyCheckmarks(to: menu)
    }

    static func applyCheckmarks(to menu: NSMenu) {
        for item in menu.items {
            guard let cmd = item.representedObject as? ChromeCommand else { continue }
            item.state = MacViewMenuCheckmarks.state(for: cmd)
        }
    }
}
