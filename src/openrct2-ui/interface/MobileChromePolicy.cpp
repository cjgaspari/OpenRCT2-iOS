/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#include "MobileChromePolicy.h"

#include <algorithm>
#include <openrct2/interface/WindowClasses.h>
#include <openrct2/interface/WindowTypes.h>

#if defined(__APPLE__) && defined(__MACH__)
    #include <TargetConditionals.h>
#endif

#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_IOS
    #define OPENRCT2_TOUCH_IOS 1
    #include "NativeScenarioPicker.iOS.h"
    #include "NativeWindowHooks.h"
    #include "chrome-core/ChromePanels.h"
#else
    #define OPENRCT2_TOUCH_IOS 0
#endif

#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_OSX
    #define OPENRCT2_MAC_GLASS 1
    #include "MacNativeUI.h"
    #include "NativeWindowHooks.h"

    #include <openrct2/interface/Window.h>
#else
    #define OPENRCT2_MAC_GLASS 0
#endif

namespace OpenRCT2::Ui
{
    bool ShouldCreateDesktopChromeWindows()
    {
#if OPENRCT2_TOUCH_IOS
        return false;
#elif OPENRCT2_MAC_GLASS
        // The AppKit/SwiftUI glass toolbar replaces the engine toolbars and
        // info panels unless UI Lab turns parkChrome off.
        return OpenRCT2MacShouldCreateDesktopChromeWindows();
#else
        return true;
#endif
    }

    bool IsWindowClassSuppressed(WindowClass cls)
    {
        if (ShouldCreateDesktopChromeWindows())
        {
            return false;
        }

        // The SwiftUI Liquid Glass park chrome replaces these desktop windows.
        switch (cls)
        {
            case WindowClass::topToolbar:
            case WindowClass::gameStatusBar:
            case WindowClass::newsTicker: // Was part of the bottom toolbar before 0.5.8.
            case WindowClass::parkInfoPanel:
            case WindowClass::dateInfoPanel:
            // Upstream 0.5.8 split the editor bottom toolbar into these two.
            case WindowClass::editorStepController:
            case WindowClass::editorStatusLine:
                return true;
            default:
                return false;
        }
    }

    bool ShouldSkipWindowCreate(WindowClass cls)
    {
#if OPENRCT2_MAC_GLASS || OPENRCT2_TOUCH_IOS
        // Native panels (shared ChromeKit views) replace these engine windows.
        if (OpenNativeWindow(cls))
        {
            return true;
        }
#endif
        // newsTickerInvalidateNewsItem() creates the ticker directly. Its
        // caller ignores the result, so skipping creation is safe; other
        // chrome windows are dereferenced after Create and are suppressed in
        // OpenWindow instead.
        return cls == WindowClass::newsTicker && !ShouldCreateDesktopChromeWindows();
    }

    std::optional<ScreenCoordsXY> GetPlatformAutoPosition(ScreenSize screenSize, ScreenSize windowSize)
    {
#if OPENRCT2_TOUCH_IOS
        // iPhone/iPad: centre auto-positioned windows instead of the desktop
        // top-left cascade. Oversized windows are clamped by the caller.
        return ScreenCoordsXY{ (screenSize.width - windowSize.width) / 2,
                               std::max(0, (screenSize.height - windowSize.height) / 2) };
#elif OPENRCT2_MAC_GLASS
        // Mac Liquid Glass: centre below the dual-top glass capsules.
        return ScreenCoordsXY{ (screenSize.width - windowSize.width) / 2,
                               std::max(WindowGetTopToolbarOffset(), (screenSize.height - windowSize.height) / 2) };
#else
        return std::nullopt;
#endif
    }

    bool OpenNativeScenarioSelect([[maybe_unused]] std::function<void(std::string_view)>& callback)
    {
#if OPENRCT2_TOUCH_IOS
        // UI Lab: the classic scenario window when switched off, as on the Mac.
        if (!Chrome::NativeSurfaceEnabled("scenarioSelect"))
            return false;
        NativeScenarioPickerOpen(std::move(callback));
        return true;
#elif OPENRCT2_MAC_GLASS
        return MacNativeScenarioSelectOpen(callback);
#else
        return false;
#endif
    }
} // namespace OpenRCT2::Ui
