/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#pragma once

#include "ChromeAction.h"

#include <cstdint>

namespace OpenRCT2::Ui::Chrome
{
    struct ChromeRouterOptions
    {
        // iPhone/iPad: centre the engine window an action opens, because the
        // desktop cascade lands under touch chrome. The Mac keeps upstream
        // placement.
        bool centreOpenedWindows = false;

        // Mac: cancel the active tool before Save / Save As, as the desktop
        // File menu does.
        bool cancelToolBeforeSave = false;
    };

    /**
     * Run a chrome action against the game and window APIs directly (window
     * classes, game actions, viewport flags), never by replaying TopToolbar
     * widget or dropdown indices.
     *
     * Returns true when the action is a router action (it ran, or it was a
     * no-op such as zoom without a main window). Returns false for the native
     * modal callbacks (scenario and load/save rows) and for unknown codes, which the
     * platform handles. Callers decide when actions are allowed (for example
     * only while a park is open).
     */
    bool RouteChromeAction(ChromeAction action, int32_t extra, const ChromeRouterOptions& options);

    // True for scenario*/loadSave* codes that only a platform modal handles.
    bool IsChromeModalAction(ChromeAction action);

    // Whether a view toggle action is currently on (for menu checkmarks).
    // False for actions that are not sticky toggles.
    bool ChromeViewToggleIsOn(ChromeAction action);
} // namespace OpenRCT2::Ui::Chrome

// Menu checkmarks for the Swift chrome on both platforms: whether the view
// toggle with this `ChromeAction` code is on.
extern "C" bool OpenRCT2ChromeViewToggleIsOn(int32_t code);
