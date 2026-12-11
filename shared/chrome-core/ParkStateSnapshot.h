/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#pragma once

#include <cstdint>
#include <openrct2/core/Money.hpp>

namespace OpenRCT2::Ui::Chrome
{
    // Everything the park chrome shows, captured once per frame by both
    // platforms. Compare with == to skip redundant bridge updates.
    struct ParkStateSnapshot
    {
        int Open = 0;
        int Paused = 0;       // GameIsPaused(): any pause, including modal pauses
        int PausedByUser = 0; // GAME_PAUSED_NORMAL only (the pause button state)
        int Speed = 1;
        int Muted = 0;
        uint32_t ViewportFlags = 0; // raw ViewportFlag bits (stable for plugins)
        money64 Cash = kMoney64Undefined;
        uint32_t Guests = 0;
        uint16_t Rating = 0;
        int32_t Year = -1;
        int32_t Month = -1;
        int32_t Day = -1;
        int32_t Temperature = 0;
        int32_t WeatherType = -1; // OpenRCT2::Weather::Type, -1 when unknown

        constexpr bool operator==(const ParkStateSnapshot&) const = default;
    };

    /**
     * True while a playable park is on screen: the game scene is active, the
     * legacy scene is "playing", and no title/progress/scenario-select window
     * or platform modal (platformModalOpen) is in front.
     */
    bool ChromeParkIsOpen(bool platformModalOpen);

    ParkStateSnapshot CaptureParkStateSnapshot(bool platformModalOpen);

    // Reads the current park state without the park-open gate (Open is set
    // to 1). For chrome that decides visibility itself, such as the Mac HUD.
    ParkStateSnapshot ReadParkState();

    // Short English label for a snapshot's WeatherType ("Sunny", "Rain", ...).
    const char* ChromeWeatherLabel(int32_t weatherType);
} // namespace OpenRCT2::Ui::Chrome
