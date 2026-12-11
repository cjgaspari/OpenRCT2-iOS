/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#pragma once

#include <functional>
#include <openrct2/interface/ScreenCoords.hpp>
#include <optional>
#include <string_view>

namespace OpenRCT2
{
    enum class WindowClass : uint8_t;
} // namespace OpenRCT2

namespace OpenRCT2::Ui
{
    /**
     * Fork-owned window policy for the OpenRCT2 Touch ports.
     *
     * Upstream window files stay untouched: the window manager asks this policy
     * once, at the shared open/create entry points, whether a desktop window
     * should be created or replaced by native chrome. Keep every platform
     * decision here (keyed by WindowClass) instead of adding
     * `#if TARGET_OS_*` blocks to individual window files, so upstream merges
     * do not conflict.
     */

    // False when native chrome replaces the desktop toolbars / info panels.
    bool ShouldCreateDesktopChromeWindows();

    // True when the window manager must not open a desktop window for cls.
    bool IsWindowClassSuppressed(WindowClass cls);

    // True when WindowManager::Create must return nullptr for cls: a window
    // that upstream creates directly (not through OpenWindow) is hidden, or a
    // native platform window was shown in its place.
    bool ShouldSkipWindowCreate(WindowClass cls);

    // Platform placement for auto-positioned windows; nullopt keeps the
    // upstream corner cascade.
    std::optional<ScreenCoordsXY> GetPlatformAutoPosition(ScreenSize screenSize, ScreenSize windowSize);

    // True when a native scenario picker handled the request.
    bool OpenNativeScenarioSelect(std::function<void(std::string_view)>& callback);
} // namespace OpenRCT2::Ui
