/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#pragma once

#include <cstdint>

namespace OpenRCT2::Ui::Chrome
{
    /**
     * The one action vocabulary shared by the iPhone/iPad and Mac chrome.
     *
     * Values travel through the Swift @_cdecl bridges as Int32, so they are
     * stable: never renumber, only append. Values 1-43 are the original iOS
     * kNativeChrome* codes (the iOS Swift ParkChromeAction enum mirrors them);
     * 44+ were added for the Mac toolbar, menu bar, title chrome and toasts.
     *
     * `extra` conventions (see ChromeActionRouter.cpp):
     * - view toggles: -1 toggles, 0 turns the effect off, 1 turns it on.
     * - gameSpeed: 1-4 or 8 sets that speed, anything else cycles 1-4.
     * - titleTools: the TitleMenu "Game Tools" row (0 editor ... 4 user folder).
     * - network: 1 reconnects, anything else opens the multiplayer window.
     */
    enum class ChromeAction : int32_t
    {
        none = 0,

        // Build and park management (iOS 1-22).
        buildNewRide = 1,
        trees = 2,
        paths = 3,
        land = 4,
        water = 5,
        clearScenery = 6,
        rideList = 7,
        parkInformation = 8,
        staffList = 9,
        guestList = 10,
        finances = 11,
        research = 12,
        recentNews = 13,
        map = 14,
        extraViewport = 15,
        viewClipping = 16,
        transparency = 17,
        saveGameAs = 18, // iOS "LoadSave": Save As
        options = 19,
        about = 20,
        cheats = 21,
        tileInspector = 22,

        // Playback and camera (iOS 23-27).
        pause = 23,
        gameSpeed = 24,
        zoomIn = 25,
        zoomOut = 26,
        rotateClockwise = 27,

        // Viewport toggles (iOS 28-34).
        viewUnderground = 28,
        viewSeeThroughRides = 29,
        viewSeeThroughScenery = 30,
        viewGuests = 31,
        viewStaff = 32,
        viewPathIssues = 33,
        viewHeightMarks = 34,

        quitToMenu = 35,

        // Native modal callbacks (iOS 36-43), handled by the platform modal.
        scenarioStart = 36,
        scenarioCancel = 37,
        scenarioSource = 38,
        scenarioPreview = 39,
        loadSaveSelect = 40,
        loadSaveCancel = 41,
        loadSaveCommit = 42,
        loadGame = 43, // load browser directly (no save prompt)

        // File menu (Mac toolbar, menu bar and title).
        newGame = 44,
        loadGamePrompt = 45, // save prompt first, then load
        saveGame = 46,
        screenshot = 47,
        giantScreenshot = 48,
        fileBugReport = 49,
        exitGame = 50,

        // More playback, camera and view toggles.
        toggleMute = 51,
        rotateAntiClockwise = 52,
        viewTransparentWater = 53,
        viewHideBase = 54,
        viewHideVertical = 55,
        viewHideVehicles = 56,
        viewHideVegetation = 57,
        viewHidePaths = 58,
        viewHideSupports = 59,
        viewLandHeights = 60,
        viewTrackHeights = 61,
        viewPathHeights = 62,
        viewClipToggle = 63, // opens View Clipping, or toggles the clip when it is open
        mapGenerator = 64,

        // Multiplayer and debug.
        network = 65,
        chat = 66,
        console = 67,
        debugPaint = 68,
        serverList = 69,

        // Cheats menu.
        objectSelection = 70,
        inventionList = 71,
        scenarioOptions = 72,
        cheatSandboxMode = 73,
        cheatDisableClearance = 74,
        cheatDisableSupportLimits = 75,

        // Title "Game Tools" and window management.
        titleTools = 76,
        closeTopWindow = 77,
        closeAllWindows = 78,
        keyboardShortcuts = 79,

        // News toast.
        newsSubject = 80,
        newsLocate = 81,
    };

    constexpr int32_t kChromeExtraToggle = -1;

    constexpr ChromeAction ChromeActionFromCode(int32_t code)
    {
        return static_cast<ChromeAction>(code);
    }

    constexpr int32_t ChromeActionCode(ChromeAction action)
    {
        return static_cast<int32_t>(action);
    }

    // Short, stable name for logs and Simulator proofs ("build-ride", "pause").
    const char* ChromeActionLogName(ChromeAction action);
} // namespace OpenRCT2::Ui::Chrome
