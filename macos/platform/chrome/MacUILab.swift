/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * UI Lab — per-surface native vs classic engine toggles + loading preference.
 * Persisted in UserDefaults. Develop menu (debugging tools on): ⌥⌘U.
 * Rule: every native surface MUST have a toggle (incl. title/startup).
 * The prefs and the panel are shared ChromeKit code (ChromeInterfacePrefs /
 * ChromeLabPanels); this file keeps the Mac names and C entry points.
 *****************************************************************************/

import SwiftUI

typealias MacUISurface = ChromeUISurface
typealias MacUILabPrefs = ChromeUILabPrefs
typealias MacNewsToastEdge = ChromeNewsToastEdge

@_silgen_name("OpenRCT2MacUINotifySurfaceChanged")
func OpenRCT2MacUINotifySurfaceChanged(_ surfaceId: UnsafePointer<CChar>)

enum MacUILab {
    @MainActor
    static func show() -> Bool {
        MacPanelPresenter.register()
        return MacPanelPresenter.shared.present(ChromePanelRequest(kind: .uiLab))
    }
}

@_cdecl("OpenRCT2MacNativeUILabShow")
func OpenRCT2MacNativeUILabShow() -> Bool {
    MainActor.assumeIsolated { MacUILab.show() }
}

/// C++ Present gates — return false to use classic engine UI.
/// Safe from any thread (JobPool / BackgroundWorker call this during load).
@_cdecl("OpenRCT2MacUINativeEnabled")
func OpenRCT2MacUINativeEnabled(_ surfaceId: UnsafePointer<CChar>?) -> Bool {
    guard let surfaceId else { return true }
    return chromeUINativeEnabled(String(cString: surfaceId))
}
