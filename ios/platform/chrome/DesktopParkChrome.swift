/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// The Mac Liquid Glass park chrome on a large touch screen (the open iPhone
/// Duo inner display, iPad): the shared ChromeKit toolbar groups along the top
/// with SwiftUI pop-up menus, and the status and date pills along the bottom.
/// `ChromeRegionPlanner.interfaceMode` decides when it shows.
struct DesktopParkChrome: View {
    @Bindable var model: ParkChromeModel
    var layout: ParkChromeLayoutContext

    /// Glass HUD size and toolbar prefs, shared with the Mac (Options →
    /// Interface, UI Lab).
    @Bindable private var prefs = ChromeUILabPrefs.shared

    /// Touch-sized glass buttons (the Mac HUD uses 1), times the Glass UI size.
    private var scale: CGFloat { 1.3 * CGFloat(prefs.glassChromeScale) }
    private var bottomPillInsets: (leading: CGFloat, trailing: CGFloat) {
        let safe = layout.inputs.safeArea
        // Match compact chrome corner geometry: content starts at safe + 12.
        // The container already adds the +12 outer inset, so apply only safe.
        return (max(0, safe.leading), max(0, safe.trailing))
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                DesktopToolbar(availableWidth: proxy.size.width, context: toolbarContext)
            }
            .frame(height: 36 * scale + 16)
            // Keep the toolbar row clear of the status bar and other
            // occlusions (a vertical system bar on the Duo inner display).
            .padding(.leading, topRowInsets.leading)
            .padding(.trailing, topRowInsets.trailing)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("openrct2.touch.desktopToolbar")

            Spacer(minLength: 0)

            GlassEffectContainer(spacing: 24) {
                HStack(alignment: .bottom, spacing: 12) {
                    Menu {
                        Section("Park") {
                            ForEach(ChromeMenuCatalog.park) { item in
                                Button {
                                    model.queueParkMenu(item.action)
                                } label: {
                                    ChromeMenuLabel(item: item)
                                }
                            }
                        }
                    } label: {
                        ChromeParkStatusPill(
                            cash: model.cash,
                            guests: model.guests,
                            rating: model.rating,
                            scale: scale,
                            identifier: "openrct2.touch.desktopStatus")
                    }
                    .menuOrder(.fixed)
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .accessibilityLabel("Park information")
                    .accessibilityHint("Opens park information")
                    .accessibilityIdentifier("openrct2.touch.desktopStatusMenu")
                    Spacer(minLength: 8)
                    ChromeDateWeatherPill(
                        date: model.date,
                        temperature: model.temperature,
                        weather: model.weather,
                        scale: scale,
                        identifier: "openrct2.touch.desktopDate")
                }
            }
            .padding(.leading, bottomPillInsets.leading)
            .padding(.trailing, bottomPillInsets.trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("openrct2.touch.desktopChrome")
    }

    /// Leading/trailing room the top row leaves for occlusions that reach
    /// into it, from the host-measured (leading-based) inputs.
    private var topRowInsets: (leading: CGFloat, trailing: CGFloat) {
        let inputs = layout.inputs
        let width = inputs.containerSize.width
        let rowTop = inputs.safeArea.top
        let row = CGRect(x: 0, y: rowTop, width: width, height: 36 * scale + 28)
        var leading: CGFloat = 0
        var rects = inputs.occlusions.filter { $0.intersects(row) }
        if let bar = inputs.trailingBarFrame, bar.intersects(row) {
            rects.append(bar)
        }
        for rect in rects where rect.width < width / 2 {
            if rect.midX <= width / 2 {
                leading = max(leading, rect.maxX - inputs.safeArea.leading - 12 + 8)
            }
        }
        return (max(0, leading), 0)
    }

    private var toolbarContext: DesktopToolbarContext {
        var context = DesktopToolbarContext()
        context.isPaused = model.isPaused
        context.isMuted = model.isMuted
        context.speed = model.speed
        context.scale = scale
        // Measured on the Duo inner display at 100%: 52 pt glass circles, 8 pt apart.
        context.buttonPitch = 62 * CGFloat(prefs.glassChromeScale)
        context.identifierPrefix = "openrct2.touch.desktop"
        context.useInGameIcons = prefs.toolbarIconMode == .nativeInGame
        context.tintIcons = prefs.tintToolbarIcons
        // Options → Interface toolbar buttons, as on the Mac (Debug follows
        // Debugging tools). Multiplayer is outside the touch release.
        _ = prefs.toolbarEpoch
        context.isShown = { item in
            item.isAvailableOnThisPlatform && item.isShownByConfig
        }
        context.onClick = { [model] item, _ in
            if let command = item.command {
                model.send(command)
            }
        }
        // Reading the flags here re-renders the menus when a toggle changes.
        let flags = model.viewportFlags
        context.menuContent = { [model] item in
            _ = flags
            return AnyView(DesktopToolbarMenu(item: item, model: model))
        }
        return context
    }
}

/// One toolbar pop-up as SwiftUI menu content: the shared rows, plus the
/// touch layout setting in the File menu.
private struct DesktopToolbarMenu: View {
    let item: ChromeToolbarItem
    @Bindable var model: ParkChromeModel

    var body: some View {
        if item == .fileMenu {
            DesktopMenuRows(entries: ChromeToolbarMenus.fileHead, onSelect: model.send)
            Divider()
            // iOS apps never quit themselves (HIG): no "Exit OpenRCT2".
            DesktopMenuRows(entries: [.item("Quit to Menu", .quitToMenu)], onSelect: model.send)
        } else if item == .debug {
            DesktopMenuRows(entries: item.menuEntries, onSelect: model.send)
            Divider()
            // The Mac Develop menu's labs.
            Button("UI Lab…") { presentLab(.uiLab) }
            Button("Glass Style Lab…") { presentLab(.glassStyleLab) }
        } else {
            DesktopMenuRows(entries: item.menuEntries, onSelect: model.send)
        }
    }

    private func presentLab(_ kind: ChromePanelKind) {
        _ = ChromePanels.presenter?.present(ChromePanelRequest(kind: kind))
    }
}
