/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#include "ParkStateSnapshot.h"

#include <openrct2-ui/interface/Window.h>
#include <openrct2/Context.h>
#include <openrct2/Game.h>
#include <openrct2/GameState.h>
#include <openrct2/OpenRCT2.h>
#include <openrct2/audio/Audio.h>
#include <openrct2/interface/Viewport.h>
#include <openrct2/interface/WindowClasses.h>
#include <openrct2/scenes/SceneManager.h>
#include <openrct2/ui/WindowManager.h>
#include <openrct2/world/Weather.h>

namespace OpenRCT2::Ui::Chrome
{
    bool ChromeParkIsOpen(bool platformModalOpen)
    {
        auto* context = OpenRCT2::GetContext();
        if (context == nullptr)
        {
            return false;
        }

        auto* sceneMgr = context->GetSceneManager();
        if (sceneMgr == nullptr || sceneMgr->getActiveScene() == nullptr
            || sceneMgr->getActiveScene() != sceneMgr->getGameScene())
        {
            return false;
        }

        if (gLegacyScene != LegacyScene::playing || isInTrackDesignerOrManager())
        {
            return false;
        }

        auto* windowMgr = GetWindowManager();
        if (windowMgr == nullptr)
        {
            return false;
        }
        if (windowMgr->FindByClass(WindowClass::progressWindow) != nullptr
            || windowMgr->FindByClass(WindowClass::titleMenu) != nullptr
            || windowMgr->FindByClass(WindowClass::titleLogo) != nullptr
            || windowMgr->FindByClass(WindowClass::titleExit) != nullptr
            || windowMgr->FindByClass(WindowClass::titleOptions) != nullptr
            || windowMgr->FindByClass(WindowClass::scenarioSelect) != nullptr || platformModalOpen)
        {
            return false;
        }

        return true;
    }

    ParkStateSnapshot CaptureParkStateSnapshot(bool platformModalOpen)
    {
        ParkStateSnapshot snapshot{};
        if (!ChromeParkIsOpen(platformModalOpen))
        {
            return snapshot;
        }
        return ReadParkState();
    }

    ParkStateSnapshot ReadParkState()
    {
        ParkStateSnapshot snapshot{};
        snapshot.Open = 1;
        snapshot.Paused = GameIsPaused() ? 1 : 0;
        snapshot.PausedByUser = (gGamePaused & GAME_PAUSED_NORMAL) != 0 ? 1 : 0;
        snapshot.Speed = gGameSpeed;
        snapshot.Muted = Audio::gGameSoundsOff ? 1 : 0;

        auto* mainWindow = WindowGetMain();
        if (mainWindow != nullptr && mainWindow->viewport != nullptr)
        {
            snapshot.ViewportFlags = mainWindow->viewport->flags.holder;
        }

        const auto& gameState = getGameState();
        snapshot.Cash = gameState.park.cash;
        snapshot.Guests = gameState.park.numGuestsInPark;
        snapshot.Rating = gameState.park.rating;
        snapshot.Year = gameState.date.GetYear();
        snapshot.Month = gameState.date.GetMonth();
        snapshot.Day = gameState.date.GetDay();
        snapshot.Temperature = gameState.weatherCurrent.temperature;
        snapshot.WeatherType = static_cast<int32_t>(gameState.weatherCurrent.weatherType);
        return snapshot;
    }

    const char* ChromeWeatherLabel(int32_t weatherType)
    {
        if (weatherType < 0)
        {
            return "—";
        }
        switch (static_cast<Weather::Type>(weatherType))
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
} // namespace OpenRCT2::Ui::Chrome
