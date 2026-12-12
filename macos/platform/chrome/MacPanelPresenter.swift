/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Mac host for the shared ChromeKit native panels: each panel kind opens in a
 * clear Liquid Glass NSPanel (dense controls, Style Lab plate), prompts use
 * NSAlert runModal and answer at once. The panel views themselves live in
 * shared/ChromeKit (ChromeSettingsPanels.swift, ChromeInfoPanels.swift).
 *****************************************************************************/

import AppKit
import SwiftUI

// MARK: - Mac names kept for the glass HUD (MacGlassChrome / MacMenuBar)

typealias MacConfigKey = ChromeConfigKey

func OpenRCT2MacNativeConfigGetBool(_ key: Int32) -> Bool { OpenRCT2ChromeConfigGetBool(key) }
func OpenRCT2MacNativeConfigSetBool(_ key: Int32, _ value: Bool) { OpenRCT2ChromeConfigSetBool(key, value) }
func OpenRCT2MacNativeConfigSave() { OpenRCT2ChromeConfigSave() }

extension Notification.Name {
    static let openRCT2MacChromePrefsDidChange = Notification.Name.openRCT2ChromePrefsDidChange
}

// MARK: - Shared dense panel chrome → clear Liquid Glass host

enum MacDensePanelHost {
    @MainActor
    static func present(title: String, size: NSSize, root: some View) -> NSPanel {
        MacGlassPanelHost.present(
            title: title,
            size: size,
            minSize: NSSize(width: min(size.width, 280), height: min(size.height, 180)),
            resizable: true,
            // Views own their padding; this only applies the Lab plate once.
            root: MacGlassContentSurface(padding: 0, platePadding: 4, cornerRadius: 12) { root }
        )
    }
}

/// About keeps its own entry (glass HUD logo, File → About) and the UI Lab gate.
enum MacAboutPanel {
    static var versionString: String = "OpenRCT2"

    @MainActor
    static func show() {
        guard MacUILabPrefs.shared.isNativeEnabled(.about) else { return }
        _ = MacPanelPresenter.shared.present(ChromePanelRequest(kind: .about))
    }
}

// MARK: - Presenter

@MainActor
final class MacPanelPresenter: ChromePanelPresenting {
    static let shared = MacPanelPresenter()

    private var panels: [ChromePanelKind: NSPanel] = [:]
    private var progressModels: [ChromePanelKind: ChromeProgressModel] = [:]

    /// Registers the Mac host for the shared panels (idempotent).
    static func register() {
        if ChromePanels.presenter == nil {
            ChromePanels.presenter = shared
        }
        // Shared UI Lab / Style Lab prefs → Mac title chrome, glass HUD,
        // menu bar and AppKit glass panels.
        ChromeUILabPrefs.onSurfaceChanged = { surface, enabled, toggled in
            if toggled, surface == .menuBar {
                MacMenuBar.setEnabled(enabled)
            }
            surface.rawValue.withCString { OpenRCT2MacUINotifySurfaceChanged($0) }
        }
        ChromeGlassStyleKnobs.onApply = {
            MacGlassPanelHost.applyLiveChrome()
        }
    }

    private struct Layout {
        var size: NSSize
        /// Recent Messages and About use the plain glass host (own plates).
        var glassHost = false
        var minSize: NSSize? = nil
        var resizable = true
        /// Panels with per-request content are rebuilt instead of refocused.
        var rebuildsWhenOpen = false
        /// The developer labs stay readable: a standard floating utility
        /// panel, not under the glass being tested.
        var utility = false
    }

    private func layout(for kind: ChromePanelKind) -> Layout {
        switch kind {
        case .options: return Layout(size: NSSize(width: 460, height: 480))
        case .cheats: return Layout(size: NSSize(width: 380, height: 420))
        case .themes: return Layout(size: NSSize(width: 360, height: 320))
        case .newCampaign: return Layout(size: NSSize(width: 380, height: 180), rebuildsWhenOpen: true)
        case .recentNews:
            return Layout(size: NSSize(width: 440, height: 380), glassHost: true, minSize: NSSize(width: 360, height: 260))
        case .about:
            return Layout(
                size: NSSize(width: 420, height: 320), glassHost: true, minSize: NSSize(width: 360, height: 260),
                resizable: false)
        case .objectLoadError: return Layout(size: NSSize(width: 480, height: 360), rebuildsWhenOpen: true)
        case .shortcutKeys: return Layout(size: NSSize(width: 520, height: 360))
        case .customCurrency: return Layout(size: NSSize(width: 360, height: 160))
        case .debugPaint: return Layout(size: NSSize(width: 260, height: 220))
        case .transparency: return Layout(size: NSSize(width: 320, height: 280))
        case .viewClipping: return Layout(size: NSSize(width: 280, height: 180))
        case .assetPacks: return Layout(size: NSSize(width: 420, height: 280))
        case .changelog: return Layout(size: NSSize(width: 560, height: 420), rebuildsWhenOpen: true)
        case .progress, .networkStatus: return Layout(size: NSSize(width: 400, height: 90))
        case .glassStyleLab:
            return Layout(size: NSSize(width: 360, height: 560), minSize: NSSize(width: 320, height: 420), utility: true)
        case .uiLab:
            return Layout(size: NSSize(width: 400, height: 560), minSize: NSSize(width: 320, height: 360), utility: true)
        }
    }

    func present(_ request: ChromePanelRequest) -> Bool {
        let kind = request.kind
        let layout = layout(for: kind)

        var progress: ChromeProgressModel?
        if kind.isStatus {
            let model = progressModels[kind] ?? ChromeProgressModel()
            model.caption = request.text
            model.current = 0
            model.total = 0
            progressModels[kind] = model
            progress = model
        }

        if let panel = panels[kind], panel.isVisible {
            if layout.rebuildsWhenOpen {
                panel.close()
                panels[kind] = nil
            } else {
                panel.makeKeyAndOrderFront(nil)
                if layout.utility {
                    NSApp.activate(ignoringOtherApps: true)
                }
                return true
            }
        }

        if layout.utility {
            panels[kind] = presentUtilityPanel(request: request, layout: layout)
            return true
        }

        let root = ChromePanelContent(request: request, progress: progress)
        let panel: NSPanel
        if layout.glassHost {
            panel = MacGlassPanelHost.present(
                title: request.title,
                size: layout.size,
                minSize: layout.minSize ?? NSSize(width: 320, height: 200),
                resizable: layout.resizable,
                root: root
            )
        } else {
            panel = MacDensePanelHost.present(title: request.title, size: layout.size, root: root)
        }
        panels[kind] = panel
        return true
    }

    private func presentUtilityPanel(request: ChromePanelRequest, layout: Layout) -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: layout.size),
            styleMask: [.titled, .closable, .resizable, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        panel.title = request.title
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        if let minSize = layout.minSize {
            panel.minSize = minSize
        }
        let host = NSHostingView(rootView: ChromePanelContent(request: request))
        host.frame = panel.contentView?.bounds ?? .zero
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        return panel
    }

    func updateProgress(_ kind: ChromePanelKind, current: UInt32, total: UInt32) {
        guard let model = progressModels[kind] else { return }
        model.current = current
        model.total = total
    }

    func close(_ kind: ChromePanelKind) {
        panels[kind]?.close()
        panels[kind] = nil
    }

    func presentPrompt(_ prompt: ChromePromptRequest) -> Bool {
        if prompt.isTextInput {
            let result = MacNativeTextInput.prompt(title: prompt.title, message: prompt.message, initial: prompt.initialText)
            prompt.answer(result == nil ? 1 : 0, text: result ?? "")
        } else {
            let choice = MacNativeAlerts.confirm(
                title: prompt.title,
                message: prompt.message,
                button0: prompt.buttons.first ?? "OK",
                button1: prompt.buttons.count > 1 ? prompt.buttons[1] : nil,
                button2: prompt.buttons.count > 2 ? prompt.buttons[2] : nil
            )
            prompt.answer(choice)
        }
        return true
    }

    var canChangeShortcuts: Bool { true }

    func changeShortcut(id: String) {
        _ = MacChangeShortcutAlert.present(id: id)
    }
}

@_cdecl("OpenRCT2MacPanelsRegister")
func OpenRCT2MacPanelsRegister() {
    MainActor.assumeIsolated { MacPanelPresenter.register() }
}
