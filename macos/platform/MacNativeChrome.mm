/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Dispatches Mac Liquid Glass toolbar actions using WIDX codes. For classic
 * dropdown widgets, `extra` is the dropdown index (FileMenuDdidx, etc.).
 *****************************************************************************/

    #include "MacNativeChrome.h"

#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_OSX

    #include "MacCocoaWindow.h"
    #include "MacNativeUI.h"
    #include "chrome-core/ChromeActionRouter.h"
    #include "chrome-core/ParkStateSnapshot.h"

    #include <SDL.h>
    #include <cstdio>
    #include <string>
    #include <string_view>

    #include <openrct2-ui/UiContext.h>
    #include <openrct2-ui/interface/InGameConsole.h>
    #include <openrct2-ui/interface/Window.h>
    #include <openrct2-ui/windows/Windows.h>
    #include <openrct2/ui/UiContext.h>
    #include <openrct2/Cheats.h>
    #include <openrct2/Context.h>
    #include <openrct2/Date.h>
    #include <openrct2/Diagnostic.h>
    #include <openrct2/Game.h>
    #include <openrct2/GameState.h>
    #include <openrct2/OpenRCT2.h>
    #include <openrct2/Version.h>
    #include <openrct2/actions/GameActionRunner.h>
    #include <openrct2/actions/general/GameSetSpeedAction.h>
    #include <openrct2/actions/general/LoadOrQuitAction.h>
    #include <openrct2/actions/general/PauseToggleAction.h>
    #include <openrct2/audio/Audio.h>
    #include <openrct2/config/Config.h>
    #include <openrct2-ui/interface/Chat.h>
    #include <openrct2/interface/Screenshot.h>
    #include <openrct2/interface/Viewport.h>
    #include <openrct2/interface/Window.h>
    #include <openrct2/network/Network.h>
    #include <openrct2/ui/WindowManager.h>
    #include <openrct2/management/NewsItem.h>
    #include <openrct2/world/Weather.h>
    #include <openrct2/PlatformEnvironment.h>
    #include <openrct2/scenes/SceneManager.h>
    #include <openrct2/scenes/editor/EditorScene.h>

    #import <AppKit/AppKit.h>
    #import <Foundation/Foundation.h>

extern "C" {
void* OpenRCT2MacChromeAttach(void* contentView, void (*onAction)(int32_t, int32_t));
void OpenRCT2MacChromeDetach(void* session);
void OpenRCT2MacChromeBringToFront(void* session);
void OpenRCT2MacChromeSetIconPath(void* session, const char* path);
void OpenRCT2MacChromeSetCleanedSpritePath(void* session, const char* path);
void OpenRCT2MacChromeSetVersion(void* session, const char* version);
void OpenRCT2MacChromeSetStatus(
    void* session, const char* cash, const char* guests, const char* rating, const char* date, const char* temp,
    const char* weather);
void OpenRCT2MacChromeSetState(void* session, bool paused, bool muted, uint8_t speed);
void OpenRCT2MacChromeSetNewsToast(void* session, const char* message, bool showSubject, bool showLocate);
void OpenRCT2MacChromeSetParkChromeVisible(void* session, bool visible);
void OpenRCT2MacChromeSetTitleChromeVisible(void* session, bool visible);
void OpenRCT2MacMenuBarSetEnabled(bool enabled);
}

namespace
{
    std::string StripFormatCodes(std::string_view in)
    {
        std::string out;
        out.reserve(in.size());
        for (size_t i = 0; i < in.size();)
        {
            if (in[i] == '{')
            {
                auto end = in.find('}', i);
                if (end != std::string_view::npos)
                {
                    i = end + 1;
                    continue;
                }
            }
            out.push_back(in[i]);
            ++i;
        }
        return out;
    }
}

namespace OpenRCT2::Ui
{
    namespace
    {
        void* gMacChromeSession = nullptr;

        std::string ResolveG2IconsPath()
        {
            if (const char* root = getenv("OPENRCT2_ROOT"))
                return std::string(root) + "/resources/g2/icons";
            if (const char* data = getenv("OPENRCT2_DATA"))
                return std::string(data) + "/../../resources/g2/icons";
            return {};
        }

        std::string ResolveCleanedSpritesPath()
        {
            if (const char* root = getenv("OPENRCT2_ROOT"))
                return std::string(root) + "/macos/platform/chrome/ToolbarSprites/cleaned";
            return {};
        }

        const char* WeatherLabel(Weather::Type type)
        {
            switch (type)
            {
                case Weather::Type::sunny:
                    return "Sunny";
                case Weather::Type::partiallyCloudy:
                    return "Partly cloudy";
                case Weather::Type::cloudy:
                    return "Cloudy";
                case Weather::Type::rain:
                    return "Rain";
                case Weather::Type::heavyRain:
                    return "Heavy rain";
                case Weather::Type::thunder:
                    return "Thunder";
                case Weather::Type::snow:
                    return "Snow";
                case Weather::Type::heavySnow:
                    return "Heavy snow";
                case Weather::Type::blizzard:
                    return "Blizzard";
                default:
                    return "Clear";
            }
        }

        void MacChromeRefreshStatus()
        {
            if (gMacChromeSession == nullptr)
                return;

            // Title / park chrome gated by UI Lab (every native surface is toggleable).
            const bool onTitle = (gLegacyScene == LegacyScene::titleSequence);
            const bool nativeTitle = OpenRCT2MacUINativeEnabled("titleStartup");
            const bool nativePark = OpenRCT2MacUINativeEnabled("parkChrome");
            const bool nativeMenuBar = OpenRCT2MacUINativeEnabled("menuBar");
            OpenRCT2MacMenuBarSetEnabled(nativeMenuBar);
            OpenRCT2MacChromeSetTitleChromeVisible(gMacChromeSession, onTitle && nativeTitle);
            OpenRCT2MacChromeSetParkChromeVisible(gMacChromeSession, !onTitle && nativePark);
            if (onTitle || !nativePark)
            {
                OpenRCT2MacChromeSetNewsToast(gMacChromeSession, "", false, false);
                return;
            }

            const auto state = Chrome::ReadParkState();
            char cashBuf[64];
            char guestsBuf[64];
            char ratingBuf[64];
            char dateBuf[64];
            char tempBuf[32];
            char weatherBuf[64];

            const auto cash = state.Cash;
            if (cash < 0)
            {
                std::snprintf(
                    cashBuf, sizeof(cashBuf), "-$%lld.%lld", static_cast<long long>((-cash) / 10),
                    static_cast<long long>((-cash) % 10));
            }
            else
            {
                std::snprintf(
                    cashBuf, sizeof(cashBuf), "$%lld.%lld", static_cast<long long>(cash / 10),
                    static_cast<long long>(cash % 10));
            }

            std::snprintf(guestsBuf, sizeof(guestsBuf), "%u guests", static_cast<unsigned>(state.Guests));
            std::snprintf(ratingBuf, sizeof(ratingBuf), "Rating %u", static_cast<unsigned>(state.Rating));

            static constexpr const char* kMonths[] = { "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct" };
            const int month = state.Month;
            const char* monthName = (month >= 0 && month < 8) ? kMonths[month] : "?";
            std::snprintf(dateBuf, sizeof(dateBuf), "%s %d, Y%d", monthName, state.Day + 1, state.Year + 1);

            std::snprintf(tempBuf, sizeof(tempBuf), "%d°C", static_cast<int>(state.Temperature));
            std::snprintf(
                weatherBuf, sizeof(weatherBuf), "%s", WeatherLabel(static_cast<Weather::Type>(state.WeatherType)));

            OpenRCT2MacChromeSetStatus(gMacChromeSession, cashBuf, guestsBuf, ratingBuf, dateBuf, tempBuf, weatherBuf);
            OpenRCT2MacChromeSetState(
                gMacChromeSession, state.PausedByUser != 0, state.Muted != 0, static_cast<uint8_t>(state.Speed));

            // Bottom-center Liquid Glass news toast (replaces suppressed bottom toolbar ticker).
            auto* newsItem = getGameState().park.newsItems.getActiveMessage();
            if (newsItem != nullptr && !newsItem->isEmpty() && !newsItem->text.empty())
            {
                const auto plain = StripFormatCodes(newsItem->text);
                const bool showSubject = newsItem->typeHasSubject() && !newsItem->hasButton();
                bool showLocate = false;
                if (showSubject || newsItem->typeHasLocation())
                {
                    auto loc = News::GetSubjectLocation(newsItem->type, static_cast<int32_t>(newsItem->assoc));
                    showLocate = loc.has_value() && !newsItem->hasButton();
                }
                OpenRCT2MacChromeSetNewsToast(gMacChromeSession, plain.c_str(), showSubject, showLocate);
            }
            else
            {
                OpenRCT2MacChromeSetNewsToast(gMacChromeSession, "", false, false);
            }
        }

        void MacChromeOnAction(int32_t code, int32_t extra)
        {
            using namespace OpenRCT2::Ui::Chrome;

            const auto action = ChromeActionFromCode(code);
            LOG_INFO("Mac Liquid Glass chrome action=%s (%d) extra=%d", ChromeActionLogName(action), code, extra);

            // The native shortcuts panel replaces the engine window when present.
            if (action == ChromeAction::keyboardShortcuts && OpenRCT2MacNativeShortcutKeysPresent())
            {
                return;
            }

            ChromeRouterOptions options{};
            options.cancelToolBeforeSave = true;
            if (!RouteChromeAction(action, extra, options))
            {
                LOG_WARNING("Mac Liquid Glass chrome: unhandled action %d", code);
            }
        }
    } // namespace

    static void MacApplyImmersiveTitlebar(NSWindow* nsWindow)
    {
        if (nsWindow == nil)
            return;
        // Park fills the full window under traffic lights (CJ).
        // Re-apply after fullscreen↔windowed — SDL/AppKit often resets styleMask.
        nsWindow.styleMask |= NSWindowStyleMaskFullSizeContentView;
        nsWindow.titlebarAppearsTransparent = YES;
        nsWindow.titleVisibility = NSWindowTitleHidden;
        // Keep standard traffic lights; do not hide close/miniaturize/zoom.
    }

    static bool MacImmersiveTitlebarNeedsReapply(NSWindow* nsWindow)
    {
        if (nsWindow == nil)
            return false;
        const bool hasFullSize = (nsWindow.styleMask & NSWindowStyleMaskFullSizeContentView) != 0;
        return !hasFullSize || !nsWindow.titlebarAppearsTransparent
            || nsWindow.titleVisibility != NSWindowTitleHidden;
    }

    /// Keeps immersive titlebar after exit-fullscreen / styleMask resets.
    static NSWindow* gMacChromeWindow = nil;
    static id gMacTitlebarExitFullscreenObserver = nil;
    static id gMacTitlebarDidResizeObserver = nil;

    static void MacImmersiveTitlebarUnobserve()
    {
        NSNotificationCenter* nc = NSNotificationCenter.defaultCenter;
        if (gMacTitlebarExitFullscreenObserver != nil)
        {
            [nc removeObserver:gMacTitlebarExitFullscreenObserver];
            gMacTitlebarExitFullscreenObserver = nil;
        }
        if (gMacTitlebarDidResizeObserver != nil)
        {
            [nc removeObserver:gMacTitlebarDidResizeObserver];
            gMacTitlebarDidResizeObserver = nil;
        }
        gMacChromeWindow = nil;
    }

    static void MacImmersiveTitlebarObserve(NSWindow* nsWindow)
    {
        MacImmersiveTitlebarUnobserve();
        gMacChromeWindow = nsWindow;
        NSNotificationCenter* nc = NSNotificationCenter.defaultCenter;
        gMacTitlebarExitFullscreenObserver = [nc addObserverForName:NSWindowDidExitFullScreenNotification
                                                             object:nsWindow
                                                              queue:NSOperationQueue.mainQueue
                                                         usingBlock:^([[maybe_unused]] NSNotification* note) {
                                                             MacApplyImmersiveTitlebar(gMacChromeWindow);
                                                         }];
        gMacTitlebarDidResizeObserver = [nc addObserverForName:NSWindowDidResizeNotification
                                                        object:nsWindow
                                                         queue:NSOperationQueue.mainQueue
                                                    usingBlock:^([[maybe_unused]] NSNotification* note) {
                                                        if (MacImmersiveTitlebarNeedsReapply(gMacChromeWindow))
                                                            MacApplyImmersiveTitlebar(gMacChromeWindow);
                                                    }];
    }

    void MacNativeChromeAttach(SDL_Window* window)
    {
        @autoreleasepool
        {
            MacNativeChromeDetach();

            NSWindow* nsWindow = MacCocoaWindowFromSdl(window);
            if (nsWindow == nil)
            {
                LOG_WARNING("MacNativeChromeAttach: could not resolve NSWindow from SDL");
                return;
            }

            MacApplyImmersiveTitlebar(nsWindow);
            MacImmersiveTitlebarObserve(nsWindow);

            NSView* contentView = nsWindow.contentView;
            if (contentView == nil)
            {
                LOG_WARNING("MacNativeChromeAttach: NSWindow has no contentView");
                return;
            }

            if (!contentView.wantsLayer)
                contentView.wantsLayer = YES;

            void* contentViewPtr = static_cast<void*>(contentView);
            const char* glassEnv = getenv("OPENRCT2_MAC_GLASS");
            if (glassEnv != nullptr && (glassEnv[0] == '0') && (glassEnv[1] == '\0'))
            {
                LOG_INFO("Mac Liquid Glass chrome skipped (OPENRCT2_MAC_GLASS=0)");
                return;
            }

            gMacChromeSession = OpenRCT2MacChromeAttach(contentViewPtr, &MacChromeOnAction);
            if (gMacChromeSession == nullptr)
            {
                LOG_WARNING("MacNativeChromeAttach: Swift chrome attach failed");
                return;
            }

            const auto iconPath = ResolveG2IconsPath();
            if (!iconPath.empty())
                OpenRCT2MacChromeSetIconPath(gMacChromeSession, iconPath.c_str());

            const auto cleanedPath = ResolveCleanedSpritesPath();
            if (!cleanedPath.empty())
                OpenRCT2MacChromeSetCleanedSpritePath(gMacChromeSession, cleanedPath.c_str());

            OpenRCT2MacChromeSetVersion(gMacChromeSession, gVersionInfoFull);

            MacChromeRefreshStatus();
            LOG_INFO("Mac Liquid Glass chrome attached (Option 1 + NSMenu)");
        }
    }

    void MacNativeChromeDetach()
    {
        @autoreleasepool
        {
            MacImmersiveTitlebarUnobserve();
            if (gMacChromeSession == nullptr)
                return;
            OpenRCT2MacChromeDetach(gMacChromeSession);
            gMacChromeSession = nullptr;
        }
    }

    void MacNativeChromeTick()
    {
        @autoreleasepool
        {
            // Fullscreen→windowed can restore an opaque titlebar; heal every tick.
            if (MacImmersiveTitlebarNeedsReapply(gMacChromeWindow))
                MacApplyImmersiveTitlebar(gMacChromeWindow);

            if (gMacChromeSession == nullptr)
                return;
            OpenRCT2MacChromeBringToFront(gMacChromeSession);
            MacChromeRefreshStatus();
        }
    }

    bool MacNativeChromeHandleEvent([[maybe_unused]] const SDL_Event& event)
    {
        return false;
    }
} // namespace OpenRCT2::Ui

#endif // TARGET_OS_OSX
