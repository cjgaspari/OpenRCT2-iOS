/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI
import UIKit

/// The single hosting controller for the whole park chrome. It fills the
/// scene; `ParkChromePassThroughView` forwards touches that miss a control.
/// The SwiftUI tree ignores the safe area because `ChromeRegionLayout` places
/// controls from the host-measured (corner-adapted) safe area.
final class ParkChromeHostingController<Content: View>: UIHostingController<Content> {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.isOpaque = false
        safeAreaRegions = []
    }

    // Menu morph reports a compact preferred size; do not let that resize SDL.
    override var preferredContentSize: CGSize {
        get { CGSize(width: 1, height: 1) }
        set {}
    }
}
