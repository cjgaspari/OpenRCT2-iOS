/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Live Mac Glass Style Dev Panel — every knob applies immediately to
 * registered scenario/load (and other) MacGlassPanelHost windows.
 * Develop menu (debugging tools on): ⌥⌘G. The panel is shared ChromeKit code
 * (ChromeLabPanels.swift); this file keeps the Mac entry points.
 *****************************************************************************/

import SwiftUI

enum MacGlassStyleLab {
    @MainActor
    static func show() -> Bool {
        MacPanelPresenter.register()
        return MacPanelPresenter.shared.present(ChromePanelRequest(kind: .glassStyleLab))
    }
}

@_cdecl("OpenRCT2MacNativeGlassStyleLabShow")
func OpenRCT2MacNativeGlassStyleLabShow() -> Bool {
    MainActor.assumeIsolated { MacGlassStyleLab.show() }
}
