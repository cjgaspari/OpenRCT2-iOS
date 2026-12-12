/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import Foundation

/// Semantic chrome actions shared by the iPhone/iPad and Mac chrome.
///
/// Keep these values identical to the C++ `ChromeAction` enum in
/// `shared/chrome-core/ChromeAction.h`: the raw value is the action code sent
/// across the C bridge.
enum ChromeAction: Int32 {
    case constructRide = 1
    case scenery = 2
    case footpath = 3
    case land = 4
    case water = 5
    case clearScenery = 6
    case rideList = 7
    case parkInformation = 8
    case staffList = 9
    case guestList = 10
    case finances = 11
    case research = 12
    case recentNews = 13
    case map = 14
    case extraViewport = 15
    case viewClipping = 16
    case transparency = 17
    case loadSave = 18
    case options = 19
    case about = 20
    case cheats = 21
    case tileInspector = 22
    case pause = 23
    case gameSpeed = 24
    case zoomIn = 25
    case zoomOut = 26
    case rotateCW = 27
    case viewUnderground = 28
    case viewSeeThroughRides = 29
    case viewSeeThroughScenery = 30
    case viewGuests = 31
    case viewStaff = 32
    case viewPathIssues = 33
    case viewHeightMarks = 34
    case quitToMenu = 35
    case scenarioStart = 36
    case scenarioCancel = 37
    case scenarioSource = 38
    case scenarioPreview = 39
    case loadSaveSelect = 40
    case loadSaveCancel = 41
    case loadSaveCommit = 42
    case loadGame = 43

    // File, playback and camera commands used by the Mac menus and toolbar.
    case newGame = 44
    case loadGamePrompt = 45
    case saveGame = 46
    case screenshot = 47
    case giantScreenshot = 48
    case fileBugReport = 49
    case exitGame = 50
    case toggleMute = 51
    case rotateCCW = 52

    // View toggles beyond the touch set (extra: -1 toggles, 0 off, 1 on).
    case viewTransparentWater = 53
    case viewHideBase = 54
    case viewHideVertical = 55
    case viewHideVehicles = 56
    case viewHideVegetation = 57
    case viewHidePaths = 58
    case viewHideSupports = 59
    case viewLandHeights = 60
    case viewTrackHeights = 61
    case viewPathHeights = 62
    case viewClipToggle = 63
    case mapGenerator = 64

    // Multiplayer and debug.
    case network = 65 // extra 1 reconnects, otherwise opens the window
    case chat = 66
    case console = 67
    case debugPaint = 68
    case serverList = 69

    // Cheats menu.
    case objectSelection = 70
    case inventionList = 71
    case scenarioOptions = 72
    case cheatSandboxMode = 73
    case cheatDisableClearance = 74
    case cheatDisableSupportLimits = 75

    // Title and window management.
    case titleTools = 76 // extra: 0 editor, 1 convert save, 2 track designer, 3 track manager, 4 user folder
    case closeTopWindow = 77
    case closeAllWindows = 78
    case keyboardShortcuts = 79

    // News toast.
    case newsSubject = 80
    case newsLocate = 81

    static let extraXor: Int32 = -1
}

/// One action plus its extra argument, as sent across the C bridge.
struct ChromeCommand: Equatable {
    let action: ChromeAction
    var extra: Int32 = 0

    init(_ action: ChromeAction, extra: Int32 = 0) {
        self.action = action
        self.extra = extra
    }
}

/// Viewport flag bits mirrored from upstream `VIEWPORT_FLAG_*`.
enum ChromeViewportFlag {
    static let undergroundInside: UInt32 = 1 << 0
    static let hideRides: UInt32 = 1 << 1
    static let hideScenery: UInt32 = 1 << 2
    static let hideGuests: UInt32 = 1 << 11
    static let landHeights: UInt32 = 1 << 4
    static let trackHeights: UInt32 = 1 << 5
    static let pathHeights: UInt32 = 1 << 6
    static let highlightPathIssues: UInt32 = 1 << 18
    static let hideStaff: UInt32 = 1 << 23
    static let heightMarks: UInt32 = landHeights | trackHeights | pathHeights
}
