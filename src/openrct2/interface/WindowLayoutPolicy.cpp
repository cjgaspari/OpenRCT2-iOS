/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

// Fork-owned window layout helpers declared in Window.h. Kept out of
// Window.cpp so upstream merges into that file do not conflict.

#include "../Context.h"
#include "../ui/WindowManager.h"
#include "../scenes/SceneManager.h"
#include "Widget.h"
#include "Window.h"
#include "WindowClasses.h"
#include "WindowBase.h"

#include <algorithm>

#if defined(__APPLE__) && defined(__MACH__)
    #include <TargetConditionals.h>
#endif

#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_OSX
extern "C" {
bool OpenRCT2MacShouldCreateDesktopChromeWindows(void);
int32_t OpenRCT2MacLiquidGlassChromeTopInset(void);
// Strong defs in MacNativeUI.mm (openrct2 UI). Weak stubs keep openrct2-cli linking.
__attribute__((weak)) bool OpenRCT2MacShouldCreateDesktopChromeWindows(void)
{
    return false;
}
__attribute__((weak)) int32_t OpenRCT2MacLiquidGlassChromeTopInset(void)
{
    return 72;
}
}
#endif

namespace OpenRCT2
{
    int32_t WindowGetTopToolbarOffset()
    {
#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_IOS
        return 0;
#else
        auto sceneManager = GetContext()->GetSceneManager();
        if (sceneManager->getActiveScene() == sceneManager->getTitleScene())
        {
            return 0;
        }
    #if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_OSX
        // Mac Liquid Glass: glass HUD inset, or the classic toolbar height
        // when UI Lab disables parkChrome.
        if (!OpenRCT2MacShouldCreateDesktopChromeWindows())
            return OpenRCT2MacLiquidGlassChromeTopInset();
    #endif
        return kTopToolbarHeight + 1;
#endif
    }

    ScreenSize WindowFitToScreen(ScreenSize size)
    {
        const int32_t screenWidth = ContextGetWidth();
        const int32_t screenHeight = ContextGetHeight();
        if (screenWidth > 0)
        {
            size.width = std::min<int32_t>(size.width, screenWidth);
        }
        if (screenHeight > 0)
        {
            size.height = std::min<int32_t>(size.height, screenHeight);
        }
        size.width = std::max<int32_t>(size.width, 64);
        size.height = std::max<int32_t>(size.height, 64);
        return size;
    }

    void WindowApplyPlatformTitleLayout([[maybe_unused]] int32_t width, [[maybe_unused]] int32_t height)
    {
#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_IOS
        // Small iPhone canvases: keep the title menu, version and exit
        // buttons on screen instead of at negative desktop offsets.
        auto* windowMgr = Ui::GetWindowManager();
        if (auto* titleWind = windowMgr->FindByClass(WindowClass::titleMenu))
        {
            titleWind->windowPos.y = std::max(0, std::min(titleWind->windowPos.y, std::max(0, height - titleWind->height)));
        }
        if (auto* versionWind = windowMgr->FindByClass(WindowClass::titleVersion))
        {
            versionWind->windowPos.y = std::max(0, versionWind->windowPos.y);
        }
        if (auto* exitWind = windowMgr->FindByClass(WindowClass::titleExit))
        {
            exitWind->windowPos.x = std::max(0, exitWind->windowPos.x);
            exitWind->windowPos.y = std::max(0, exitWind->windowPos.y);
        }
#endif
    }
} // namespace OpenRCT2
