/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Settings bridge for the shared native Options panel (ChromeKit
 * ChromeOptionsPanel). Every option writes the same Config field and runs the
 * same side effects as the classic Options window (Options.cpp), so the two
 * stay interchangeable. Keys must match ChromeOptionKey in
 * ChromeSettingsPanels.swift.
 *****************************************************************************/

#include "ChromePanels.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <openrct2-ui/UiStringIds.h>
#include <openrct2-ui/interface/Theme.h>
#include <openrct2-ui/interface/Window.h>
#include <openrct2/Context.h>
#include <openrct2/GameState.h>
#include <openrct2/PlatformEnvironment.h>
#include <openrct2/actions/GameActionRunner.h>
#include <openrct2/actions/general/ScenarioSetSettingAction.h>
#include <openrct2/audio/Audio.h>
#include <openrct2/audio/AudioContext.h>
#include <openrct2/config/Config.h>
#include <openrct2/core/EnumUtils.hpp>
#include <openrct2/drawing/Drawing.Screen.h>
#include <openrct2/drawing/IDrawingEngine.h>
#include <openrct2/drawing/NewDrawing.h>
#include <openrct2/drawing/ScrollingText.h>
#include <openrct2/entity/Peep.h>
#include <openrct2/interface/Viewport.h>
#include <openrct2/interface/Window.h>
#include <openrct2/interface/WindowClasses.h>
#include <openrct2/localisation/Currency.h>
#include <openrct2/localisation/Formatting.h>
#include <openrct2/localisation/Language.h>
#include <openrct2/localisation/Localisation.Date.h>
#include <openrct2/localisation/LocalisationService.h>
#include <openrct2/network/Network.h>
#include <openrct2/paint/VirtualFloor.h>
#include <openrct2/platform/Platform.h>
#include <openrct2/rct1/Csg.h>
#include <openrct2/rct12/RCT12.h>
#include <openrct2/ride/Ride.h>
#include <openrct2/ride/RideAudio.h>
#include <openrct2/scenario/Scenario.h>
#include <openrct2/scenes/title/TitleScene.h>
#include <openrct2/scenes/title/TitleSequenceManager.h>
#include <openrct2/ui/UiContext.h>
#include <openrct2/ui/WindowManager.h>
#include <openrct2/interface/WindowTypes.h>
#include <string>
#include <vector>

#if defined(__APPLE__) && defined(__MACH__)
    #include <TargetConditionals.h>
#endif

#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_IOS
    #define OPENRCT2_CHROME_OPTIONS_IOS 1
#else
    #define OPENRCT2_CHROME_OPTIONS_IOS 0
#endif

using namespace OpenRCT2;
using namespace OpenRCT2::Audio;
using namespace OpenRCT2::Drawing;
using namespace OpenRCT2::Ui;

namespace
{
    // Grouped as the classic Options tabs. Values are shared with Swift.
    enum OptionKey : int32_t
    {
        // Display
        kFullscreenMode = 100,
        kResolution = 101,
        kWindowScale = 102, // percent
        kDrawingEngine = 103,
        kFrameRateLimit = 104,
        kShowFPS = 105,
        kMultithreading = 106,
        kMinimiseFocusLoss = 107,
        kDisableScreensaver = 108,

        // Rendering
        kLandscapeSmoothing = 110,
        kGridlines = 111,
        kUpperCaseBanners = 112,
        kShowGuestPurchases = 113,
        kTransparentScreenshot = 114,
        kVirtualFloor = 115,
        kDayNightCycle = 116,
        kLightFx = 117,
        kLightFxVehicles = 118,
        kWeatherEffects = 119,
        kDisableLightning = 120,

        // Culture
        kLanguage = 130,
        kCurrency = 131,
        kDistance = 132,
        kTemperature = 133,
        kHeightLabels = 134,
        kDateFormat = 135,

        // Audio
        kAudioDevice = 140,
        kMasterSound = 141,
        kMasterVolume = 142,
        kSoundEffects = 143,
        kSoundVolume = 144,
        kRideMusic = 145,
        kRideMusicVolume = 146,
        kAudioFocus = 147,
        kTitleMusic = 148,

        // Interface
        kTheme = 150,
        kToolbarButtonsCentred = 151,

        // Controls
        kEdgeScrolling = 160,
        kTrapCursor = 161,
        kInvertDrag = 162,
        kZoomToCursor = 163,
        kWindowButtonsOnLeft = 164,
        kEnlargedUi = 165,
        kTouchEnhancements = 166,
        kGamepadDeadzone = 167,    // percent
        kGamepadSensitivity = 168, // percent

        // Misc
        kTitleSequence = 170,
        kScenarioPreviews = 171,
        kScenarioUnlocking = 172,
        kAllowEarlyCompletion = 173,
        kRealNamesGuests = 174,
        kRealNamesStaff = 175,
        kAutoStaffPlacement = 176,
        kAutoOpenShops = 177,
        kInspectionInterval = 178,

        // Advanced
        kRct1Path = 180,
        kSavePluginData = 181,
        kNativeLoadSave = 182,
        kAutosaveFrequency = 183,
        kAutosaveAmount = 184,
        kDebuggingTools = 185,
        kStayConnected = 186,
        kRct1PathBrowse = 187,
        kRct1PathClear = 188,
    };

    // Classic Options tables (Options.cpp).
    constexpr StringId kFullscreenModeNames[] = {
        STR_OPTIONS_DISPLAY_WINDOWED,
        STR_OPTIONS_DISPLAY_FULLSCREEN,
        STR_OPTIONS_DISPLAY_FULLSCREEN_BORDERLESS,
    };

    constexpr StringId kDrawingEngineNames[] = {
        STR_DRAWING_ENGINE_SOFTWARE,
#ifndef DISABLE_OPENGL
        STR_DRAWING_ENGINE_OPENGL,
#endif
    };

    constexpr StringId kFrameRateLimitNames[] = {
        STR_FRAME_RATE_LIMIT_DEFAULT,
        STR_FRAME_RATE_LIMIT_VSYNC,
        STR_FRAME_RATE_LIMIT_UNRESTRICTED,
    };

    constexpr StringId kVirtualFloorNames[] = {
        STR_VIRTUAL_FLOOR_STYLE_DISABLED,
        STR_VIRTUAL_FLOOR_STYLE_TRANSPARENT,
        STR_VIRTUAL_FLOOR_STYLE_GLASSY,
    };

    constexpr StringId kDistanceNames[] = { STR_IMPERIAL, STR_METRIC, STR_SI };
    constexpr StringId kTemperatureNames[] = { STR_CELSIUS, STR_FAHRENHEIT };
    constexpr StringId kHeightLabelNames[] = { STR_HEIGHT_IN_UNITS, STR_REAL_VALUES };
    constexpr StringId kScenarioPreviewNames[] = { STR_SCENARIO_PREVIEWS_MINIMAPS, STR_SCENARIO_PREVIEWS_SCREENSHOTS };

    constexpr StringId kAutosaveNames[] = {
        STR_SAVE_EVERY_MINUTE,    STR_SAVE_EVERY_5MINUTES, STR_SAVE_EVERY_15MINUTES,
        STR_SAVE_EVERY_30MINUTES, STR_SAVE_EVERY_HOUR,     STR_SAVE_NEVER,
    };

    struct TitleThemeOption
    {
        OpenRCT2::TitleMusicKind kind;
        StringId name;
    };
    constexpr TitleThemeOption kTitleThemeOptions[] = {
        { OpenRCT2::TitleMusicKind::none, STR_OPTIONS_MUSIC_VALUE_NONE },
        { OpenRCT2::TitleMusicKind::OpenRCT2, STR_OPENRCT2_DROPDOWN },
        { OpenRCT2::TitleMusicKind::RCT1, STR_ROLLERCOASTER_TYCOON_1_DROPDOWN },
        { OpenRCT2::TitleMusicKind::RCT2, STR_ROLLERCOASTER_TYCOON_2_DROPDOWN },
        { OpenRCT2::TitleMusicKind::random, STR_OPTIONS_MUSIC_VALUE_RANDOM },
    };

    constexpr int32_t kInspectionIntervalCount = 7;
    constexpr int32_t kDateFormatCount = 4;

    std::string Plain(std::string_view text)
    {
        auto s = RCT12RemoveFormattingUTF8(text);
        for (;;)
        {
            auto open = s.find('{');
            if (open == std::string::npos)
                break;
            auto close = s.find('}', open);
            if (close == std::string::npos)
                break;
            s.erase(open, close - open + 1);
        }
        return s;
    }

    std::string StringOf(StringId id)
    {
        return Plain(LanguageGetString(id));
    }

    void CopyOut(const std::string& value, char* out, size_t outLen)
    {
        if (out == nullptr || outLen == 0)
            return;
        std::snprintf(out, outLen, "%s", value.c_str());
    }

    bool InNetwork()
    {
        return Network::GetMode() != Network::Mode::none;
    }

    bool IsRCT1TitleMusicAvailable()
    {
        auto& env = GetContext()->GetPlatformEnvironment();
        return !env.GetDirectoryPath(DirBase::rct1).empty();
    }

    // Title music choices skip RCT1 when it is not installed, as classic does.
    std::vector<TitleThemeOption> TitleThemeChoices()
    {
        std::vector<TitleThemeOption> out;
        const bool rct1 = IsRCT1TitleMusicAvailable();
        for (const auto& option : kTitleThemeOptions)
        {
            if (option.kind == OpenRCT2::TitleMusicKind::RCT1 && !rct1)
                continue;
            out.push_back(option);
        }
        return out;
    }

    bool LightFxAvailable()
    {
        const auto& g = Config::Get().general;
        return g.dayNightCycle && g.drawingEngine == DrawingEngine::softwareWithHardwareDisplay;
    }

    bool WeatherShown()
    {
        const auto& g = Config::Get().general;
        return g.renderWeatherEffects || g.renderWeatherGloom;
    }

    int32_t FrameRateLimitIndex()
    {
        const auto& g = Config::Get().general;
        if (!g.uncapFPS)
            return 0;
        return g.useVSync ? 1 : 2;
    }

    void InvalidateClass(WindowClass cls)
    {
        if (auto* windowMgr = GetWindowManager(); windowMgr != nullptr)
            windowMgr->InvalidateByClass(cls);
    }

    void InvalidateAllAndResize()
    {
        if (auto* windowMgr = GetWindowManager(); windowMgr != nullptr)
            windowMgr->InvalidateAll();
        WindowVisitEach([](WindowBase* w) { w->resizeFrame(); });
    }

    void ApplyGridlines()
    {
        if (auto* mainWindow = WindowGetMain(); mainWindow != nullptr && mainWindow->viewport != nullptr)
            mainWindow->viewport->flags.set(ViewportFlag::gridlines, Config::Get().general.alwaysShowGridlines);
    }

    void ApplyWindowScale()
    {
        Config::Save();
        GfxInvalidateScreen();
        ContextTriggerResize();
        ContextUpdateCursorScale();
    }

    // Toggle-style options: the Config bool each one writes.
    bool* BoolPtr(int32_t key)
    {
        auto& cfg = Config::Get();
        switch (key)
        {
            case kShowFPS:
                return &cfg.general.showFPS;
            case kMinimiseFocusLoss:
                return &cfg.general.minimizeFullscreenFocusLoss;
            case kDisableScreensaver:
                return &cfg.general.disableScreensaver;
            case kLandscapeSmoothing:
                return &cfg.general.landscapeSmoothing;
            case kGridlines:
                return &cfg.general.alwaysShowGridlines;
            case kUpperCaseBanners:
                return &cfg.general.upperCaseBanners;
            case kShowGuestPurchases:
                return &cfg.general.showGuestPurchases;
            case kTransparentScreenshot:
                return &cfg.general.transparentScreenshot;
            case kDayNightCycle:
                return &cfg.general.dayNightCycle;
            case kLightFx:
                return &cfg.general.enableLightFx;
            case kLightFxVehicles:
                return &cfg.general.enableLightFxForVehicles;
            case kWeatherEffects:
                return &cfg.general.renderWeatherEffects;
            case kDisableLightning:
                return &cfg.general.disableLightningEffect;
            case kMasterSound:
                return &cfg.sound.masterSoundEnabled;
            case kSoundEffects:
                return &cfg.sound.soundEnabled;
            case kRideMusic:
                return &cfg.sound.rideMusicEnabled;
            case kAudioFocus:
                return &cfg.sound.audioFocus;
            case kToolbarButtonsCentred:
                return &cfg.interface.toolbarButtonsCentred;
            case kEdgeScrolling:
                return &cfg.general.edgeScrolling;
            case kTrapCursor:
                return &cfg.general.trapCursor;
            case kInvertDrag:
                return &cfg.general.invertViewportDrag;
            case kZoomToCursor:
                return &cfg.general.zoomToCursor;
            case kWindowButtonsOnLeft:
                return &cfg.interface.windowButtonsOnTheLeft;
            case kEnlargedUi:
                return &cfg.interface.enlargedUi;
            case kTouchEnhancements:
                return &cfg.interface.touchEnhancements;
            case kScenarioUnlocking:
                return &cfg.general.scenarioUnlockingEnabled;
            case kAllowEarlyCompletion:
                return &cfg.general.allowEarlyCompletion;
            case kRealNamesGuests:
                return &cfg.general.showRealNamesOfGuests;
            case kRealNamesStaff:
                return &cfg.general.showRealNamesOfStaff;
            case kAutoStaffPlacement:
                return &cfg.general.autoStaffPlacement;
            case kAutoOpenShops:
                return &cfg.general.autoOpenShops;
            case kSavePluginData:
                return &cfg.general.savePluginData;
            case kNativeLoadSave:
                return &cfg.general.useNativeBrowseDialog;
            case kDebuggingTools:
                return &cfg.general.debuggingTools;
            case kStayConnected:
                return &cfg.network.stayConnected;
            default:
                return nullptr;
        }
    }

    // Classic side effects after a toggle (Options.cpp *MouseUp handlers).
    void AfterToggle(int32_t key)
    {
        auto& cfg = Config::Get();
        switch (key)
        {
            case kDisableScreensaver:
                ApplyScreenSaverLockSetting();
                break;
            case kLandscapeSmoothing:
                GfxInvalidateScreen();
                break;
            case kGridlines:
                GfxInvalidateScreen();
                ApplyGridlines();
                break;
            case kUpperCaseBanners:
                Drawing::ScrollingText::invalidate();
                break;
            case kWeatherEffects:
                cfg.general.renderWeatherGloom = cfg.general.renderWeatherEffects;
                GfxInvalidateScreen();
                break;
            case kMasterSound:
                if (!cfg.sound.masterSoundEnabled)
                    Pause();
                else
                    Resume();
                InvalidateClass(WindowClass::topToolbar);
                break;
            case kRideMusic:
                if (!cfg.sound.rideMusicEnabled)
                    RideAudio::StopAllChannels();
                break;
            case kToolbarButtonsCentred:
                InvalidateClass(WindowClass::topToolbar);
                break;
            case kTrapCursor:
                ContextSetCursorTrap(cfg.general.trapCursor);
                break;
            case kWindowButtonsOnLeft:
                InvalidateAllAndResize();
                break;
            case kEnlargedUi:
                if (!cfg.interface.enlargedUi)
                    cfg.interface.touchEnhancements = false;
                InvalidateAllAndResize();
                break;
            case kTouchEnhancements:
                if (auto* windowMgr = GetWindowManager(); windowMgr != nullptr)
                    windowMgr->InvalidateAll();
                break;
            case kScenarioUnlocking:
                InvalidateClass(WindowClass::scenarioSelect);
                break;
            case kAllowEarlyCompletion:
                // Only the server sends the setting to its clients.
                if (Network::GetMode() == Network::Mode::server)
                {
                    auto action = GameActions::ScenarioSetSettingAction(
                        GameActions::ScenarioSetSetting::allowEarlyCompletion, cfg.general.allowEarlyCompletion);
                    GameActions::Execute(&action, getGameState());
                }
                break;
            case kRealNamesGuests:
            case kRealNamesStaff:
                PeepUpdateNames();
                break;
            case kDebuggingTools:
                GfxInvalidateScreen();
                break;
            default:
                break;
        }
    }

    void SetLanguage(int32_t index)
    {
        const auto fallback = LocalisationService_GetCurrentLanguage();
        if (index == fallback - 1)
            return;
        if (!LanguageOpen(index + 1))
        {
            if (LanguageOpen(fallback))
                ContextShowError(STR_LANGUAGE_LOAD_FAILED, kStringIdNone, {});
            return;
        }
        Config::Get().general.language = index + 1;
        Config::Save();
        GfxInvalidateScreen();
    }

    void SetCurrency(int32_t value)
    {
        auto& g = Config::Get().general;
        g.currencyFormat = static_cast<CurrencyType>(value);
        Config::Save();
        GfxInvalidateScreen();
        if (g.currencyFormat == CurrencyType::custom)
            ContextOpenWindow(WindowClass::customCurrencyConfig);
    }

    void SetAudioDevice(int32_t index)
    {
        InitRideSounds(index);
        if (index < GetDeviceCount())
        {
            auto& audioContext = GetContext()->GetAudioContext();
            if (index == 0)
            {
                audioContext.SetOutputDevice("");
                Config::Get().sound.device = "";
            }
            else
            {
                const auto& deviceName = GetDeviceName(index);
                audioContext.SetOutputDevice(deviceName);
                Config::Get().sound.device = deviceName;
            }
            Config::Save();
            PlayTitleMusic();
        }
    }

    void SetTitleMusic(int32_t index)
    {
        const auto choices = TitleThemeChoices();
        if (index < 0 || static_cast<size_t>(index) >= choices.size())
            return;
        Config::Get().sound.titleMusic = choices[static_cast<size_t>(index)].kind;
        Config::Save();
        StopTitleMusic();
        if (Config::Get().sound.titleMusic != OpenRCT2::TitleMusicKind::none)
            PlayTitleMusic();
    }

    void SetTitleSequence(int32_t index)
    {
        const auto count = static_cast<int32_t>(TitleSequenceManager::GetCount());
        if (index < count)
        {
            if (index != static_cast<int32_t>(TitleGetCurrentSequence()))
            {
                Config::Get().interface.randomTitleSequence = false;
                TitleSequenceChangePreset(static_cast<size_t>(index));
                Config::Save();
            }
        }
        else if (index == count)
        {
            Config::Get().interface.randomTitleSequence = true;
            Config::Save();
        }
    }

    void BrowseRct1Path()
    {
        auto path = GetContext()->GetUiContext().ShowDirectoryDialog(LanguageGetString(STR_PATH_TO_RCT1_BROWSER));
        if (path.empty())
            return;
        if (!Csg1datPresentAtLocation(path))
        {
            ContextShowError(STR_PATH_TO_RCT1_WRONG_ERROR, kStringIdNone, {});
            return;
        }
        if (!Csg1idatPresentAtLocation(path))
        {
            ContextShowError(STR_PATH_TO_RCT1_DOES_NOT_CONTAIN_CSG1I_DAT, kStringIdNone, {});
            return;
        }
        if (!CsgAtLocationIsUsable(path))
        {
            ContextShowError(STR_PATH_TO_RCT1_IS_WRONG_VERSION, kStringIdNone, {});
            return;
        }
        Config::Get().general.rct1Path = std::move(path);
        Config::Get().interface.scenarioSelectLastTab = 0;
        Config::Save();
        ContextShowError(STR_RESTART_REQUIRED, kStringIdNone, {});
    }
} // namespace

extern "C" bool OpenRCT2ChromeOptionVisible(int32_t key)
{
    switch (key)
    {
#if OPENRCT2_CHROME_OPTIONS_IOS
        // UIKit owns the window: no fullscreen modes, resolutions or focus-loss
        // minimising; there is no mouse cursor to trap and no classic top
        // toolbar (the SwiftUI chrome replaces it); no directory picker for the
        // RCT1 path.
        case kFullscreenMode:
        case kResolution:
        case kMinimiseFocusLoss:
        case kTrapCursor:
        case kToolbarButtonsCentred:
        case kRct1Path:
        case kRct1PathBrowse:
        case kRct1PathClear:
            return false;
#endif
        case kDrawingEngine:
            return std::size(kDrawingEngineNames) > 1;
        case kNativeLoadSave:
            return GetContext()->GetUiContext().HasFilePicker();
        default:
            return true;
    }
}

extern "C" bool OpenRCT2ChromeOptionEnabled(int32_t key)
{
    const auto& cfg = Config::Get();
    switch (key)
    {
        case kResolution:
            return cfg.general.fullscreenMode == static_cast<int32_t>(FullscreenMode::fullscreen);
        case kLightFx:
            return LightFxAvailable();
        case kLightFxVehicles:
            return LightFxAvailable() && cfg.general.enableLightFx;
        case kDisableLightning:
            return WeatherShown();
        case kSoundEffects:
        case kRideMusic:
            return cfg.sound.masterSoundEnabled;
        case kTouchEnhancements:
            return cfg.interface.enlargedUi;
        case kRealNamesGuests:
        case kRealNamesStaff:
            // Fixed to the server's setting during network play.
            return !InNetwork();
        case kAllowEarlyCompletion:
            return Network::GetMode() != Network::Mode::client;
        case kRct1PathClear:
            return !cfg.general.rct1Path.empty();
        default:
            return true;
    }
}

extern "C" int32_t OpenRCT2ChromeOptionGet(int32_t key)
{
    const auto& cfg = Config::Get();
    if (key == kLightFx)
        return LightFxAvailable() && cfg.general.enableLightFx;
    if (key == kLightFxVehicles)
        return LightFxAvailable() && cfg.general.enableLightFx && cfg.general.enableLightFxForVehicles;
    if (key == kWeatherEffects)
        return WeatherShown();
    if (key == kDisableLightning)
        return !WeatherShown() || cfg.general.disableLightningEffect;
    if (key == kMultithreading)
        return cfg.general.multiThreading != 0 ? 1 : 0;
    if (auto* p = BoolPtr(key); p != nullptr)
        return *p ? 1 : 0;

    switch (key)
    {
        case kFullscreenMode:
            return cfg.general.fullscreenMode;
        case kResolution:
        {
            const auto& resolutions = GetContext()->GetUiContext().GetFullscreenResolutions();
            for (size_t i = 0; i < resolutions.size(); i++)
            {
                if (resolutions[i].Width == cfg.general.fullscreenWidth
                    && resolutions[i].Height == cfg.general.fullscreenHeight)
                    return static_cast<int32_t>(i);
            }
            return -1;
        }
        case kWindowScale:
            return static_cast<int32_t>(std::lround(cfg.general.windowScale * 100.0f));
        case kDrawingEngine:
            return EnumValue(cfg.general.drawingEngine);
        case kFrameRateLimit:
            return FrameRateLimitIndex();
        case kVirtualFloor:
            return EnumValue(cfg.general.virtualFloorStyle);
        case kLanguage:
            return LocalisationService_GetCurrentLanguage() - 1;
        case kCurrency:
            return EnumValue(cfg.general.currencyFormat);
        case kDistance:
            return EnumValue(cfg.general.measurementFormat);
        case kTemperature:
            return EnumValue(cfg.general.temperatureFormat);
        case kHeightLabels:
            return cfg.general.showHeightAsUnits ? 0 : 1;
        case kDateFormat:
            return cfg.general.dateFormat;
        case kAudioDevice:
            return GetCurrentDeviceIndex();
        case kMasterVolume:
            return cfg.sound.masterVolume;
        case kSoundVolume:
            return cfg.sound.soundVolume;
        case kRideMusicVolume:
            return cfg.sound.rideMusicVolume;
        case kTitleMusic:
        {
            const auto choices = TitleThemeChoices();
            for (size_t i = 0; i < choices.size(); i++)
            {
                if (choices[i].kind == cfg.sound.titleMusic)
                    return static_cast<int32_t>(i);
            }
            return -1;
        }
        case kTheme:
            return static_cast<int32_t>(ThemeManagerGetAvailableThemeIndex());
        case kGamepadDeadzone:
            return static_cast<int32_t>((cfg.general.gamepadDeadzone / 32767.0f) * 100);
        case kGamepadSensitivity:
            return static_cast<int32_t>(((cfg.general.gamepadSensitivity - 0.5f) / 2.5f) * 100);
        case kTitleSequence:
            return cfg.interface.randomTitleSequence ? static_cast<int32_t>(TitleSequenceManager::GetCount())
                                                     : static_cast<int32_t>(TitleGetConfigSequence());
        case kScenarioPreviews:
            return cfg.interface.scenarioPreviewScreenshots ? 1 : 0;
        case kInspectionInterval:
            return EnumValue(cfg.general.defaultInspectionInterval);
        case kAutosaveFrequency:
            return cfg.general.autosaveFrequency;
        case kAutosaveAmount:
            return cfg.general.autosaveAmount;
        default:
            return 0;
    }
}

extern "C" void OpenRCT2ChromeOptionSet(int32_t key, int32_t value)
{
    auto& cfg = Config::Get();
    if (auto* p = BoolPtr(key); p != nullptr)
    {
        // Weather shows as on when either flag is set; classic writes both.
        if (*p == (value != 0) && key != kWeatherEffects)
            return;
        *p = value != 0;
        AfterToggle(key);
        Config::Save();
        return;
    }

    switch (key)
    {
        case kMultithreading:
            // An atomic byte, not a bool (the render threads read it).
            cfg.general.multiThreading = value != 0 ? 1 : 0;
            Config::Save();
            break;
        case kFullscreenMode:
            if (value >= 0 && value < static_cast<int32_t>(std::size(kFullscreenModeNames))
                && value != cfg.general.fullscreenMode)
            {
                ContextSetFullscreenMode(value);
                cfg.general.fullscreenMode = static_cast<uint8_t>(value);
                Config::Save();
                GfxInvalidateScreen();
            }
            break;
        case kResolution:
        {
            const auto& resolutions = GetContext()->GetUiContext().GetFullscreenResolutions();
            if (value < 0 || static_cast<size_t>(value) >= resolutions.size())
                break;
            const auto& resolution = resolutions[static_cast<size_t>(value)];
            if (resolution.Width != cfg.general.fullscreenWidth || resolution.Height != cfg.general.fullscreenHeight)
            {
                cfg.general.fullscreenWidth = resolution.Width;
                cfg.general.fullscreenHeight = resolution.Height;
                if (cfg.general.fullscreenMode == static_cast<int32_t>(FullscreenMode::fullscreen))
                    ContextSetFullscreenMode(static_cast<int32_t>(FullscreenMode::fullscreen));
                Config::Save();
                GfxInvalidateScreen();
            }
            break;
        }
        case kWindowScale:
            // Classic spinner: 0.25 steps, never below 0.5.
            cfg.general.windowScale = std::max(0.5f, std::round(value / 25.0f) * 0.25f);
            ApplyWindowScale();
            break;
        case kDrawingEngine:
            if (value >= 0 && value < static_cast<int32_t>(std::size(kDrawingEngineNames))
                && value != EnumValue(cfg.general.drawingEngine))
            {
                cfg.general.drawingEngine = static_cast<DrawingEngine>(value);
                RefreshVideo();
                Config::Save();
            }
            break;
        case kFrameRateLimit:
            cfg.general.uncapFPS = value != 0;
            cfg.general.useVSync = value == 1;
            DrawingEngineSetVSync(cfg.general.useVSync);
            Config::Save();
            break;
        case kVirtualFloor:
            if (value >= 0 && value < static_cast<int32_t>(std::size(kVirtualFloorNames)))
            {
                cfg.general.virtualFloorStyle = static_cast<VirtualFloorStyles>(value);
                Config::Save();
            }
            break;
        case kLanguage:
            if (value >= 0 && value < LANGUAGE_COUNT - 1)
                SetLanguage(value);
            break;
        case kCurrency:
            if (value >= 0 && value < EnumValue(CurrencyType::count))
                SetCurrency(value);
            break;
        case kDistance:
            if (value >= 0 && value < static_cast<int32_t>(std::size(kDistanceNames)))
            {
                cfg.general.measurementFormat = static_cast<MeasurementFormat>(value);
                Config::Save();
                GfxInvalidateScreen();
            }
            break;
        case kTemperature:
            if (value >= 0 && value < static_cast<int32_t>(std::size(kTemperatureNames))
                && value != EnumValue(cfg.general.temperatureFormat))
            {
                cfg.general.temperatureFormat = static_cast<TemperatureUnit>(value);
                Config::Save();
                GfxInvalidateScreen();
            }
            break;
        case kHeightLabels:
            cfg.general.showHeightAsUnits = value == 0;
            Config::Save();
            GfxInvalidateScreen();
            break;
        case kDateFormat:
            if (value >= 0 && value < kDateFormatCount && value != cfg.general.dateFormat)
            {
                cfg.general.dateFormat = static_cast<uint8_t>(value);
                Config::Save();
                GfxInvalidateScreen();
            }
            break;
        case kAudioDevice:
            if (value >= 0)
                SetAudioDevice(value);
            break;
        // Sliders: saved once when the drag ends (OpenRCT2ChromeConfigSave),
        // as the classic window saves them on close.
        case kMasterVolume:
            cfg.sound.masterVolume = static_cast<uint8_t>(std::clamp(value, 0, 100));
            break;
        case kSoundVolume:
            cfg.sound.soundVolume = static_cast<uint8_t>(std::clamp(value, 0, 100));
            break;
        case kRideMusicVolume:
            cfg.sound.rideMusicVolume = static_cast<uint8_t>(std::clamp(value, 0, 100));
            break;
        case kGamepadDeadzone:
            cfg.general.gamepadDeadzone = static_cast<int32_t>((std::clamp(value, 0, 100) / 100.0f) * 32767);
            break;
        case kGamepadSensitivity:
            cfg.general.gamepadSensitivity = 0.5f + (std::clamp(value, 0, 100) / 100.0f) * 2.5f;
            break;
        case kTitleMusic:
            SetTitleMusic(value);
            break;
        case kTheme:
            if (value >= 0 && static_cast<size_t>(value) < ThemeManagerGetNumAvailableThemes())
                ThemeManagerSetActiveAvailableTheme(static_cast<size_t>(value));
            Config::Save();
            break;
        case kTitleSequence:
            if (value >= 0)
                SetTitleSequence(value);
            break;
        case kScenarioPreviews:
            if ((value != 0) != cfg.interface.scenarioPreviewScreenshots)
            {
                cfg.interface.scenarioPreviewScreenshots = value != 0;
                Config::Save();
                InvalidateClass(WindowClass::scenarioSelect);
            }
            break;
        case kInspectionInterval:
            if (value >= 0 && value < kInspectionIntervalCount
                && value != EnumValue(cfg.general.defaultInspectionInterval))
            {
                cfg.general.defaultInspectionInterval = static_cast<RideInspection>(value);
                Config::Save();
            }
            break;
        case kAutosaveFrequency:
            if (value >= AUTOSAVE_EVERY_MINUTE && value <= AUTOSAVE_NEVER && value != cfg.general.autosaveFrequency)
            {
                cfg.general.autosaveFrequency = static_cast<uint8_t>(value);
                Config::Save();
            }
            break;
        case kAutosaveAmount:
            if (value >= 1 && value != cfg.general.autosaveAmount)
            {
                cfg.general.autosaveAmount = value;
                Config::Save();
            }
            break;
        case kRct1PathBrowse:
            BrowseRct1Path();
            break;
        case kRct1PathClear:
            if (!cfg.general.rct1Path.empty())
            {
                cfg.general.rct1Path.clear();
                Config::Save();
            }
            break;
        default:
            break;
    }
}

extern "C" int32_t OpenRCT2ChromeOptionChoiceCount(int32_t key)
{
    switch (key)
    {
        case kFullscreenMode:
            return static_cast<int32_t>(std::size(kFullscreenModeNames));
        case kResolution:
            return static_cast<int32_t>(GetContext()->GetUiContext().GetFullscreenResolutions().size());
        case kDrawingEngine:
            return static_cast<int32_t>(std::size(kDrawingEngineNames));
        case kFrameRateLimit:
            return static_cast<int32_t>(std::size(kFrameRateLimitNames));
        case kVirtualFloor:
            return static_cast<int32_t>(std::size(kVirtualFloorNames));
        case kLanguage:
            return LANGUAGE_COUNT - 1;
        case kCurrency:
            return EnumValue(CurrencyType::count);
        case kDistance:
            return static_cast<int32_t>(std::size(kDistanceNames));
        case kTemperature:
            return static_cast<int32_t>(std::size(kTemperatureNames));
        case kHeightLabels:
            return static_cast<int32_t>(std::size(kHeightLabelNames));
        case kDateFormat:
            return kDateFormatCount;
        case kAudioDevice:
            PopulateDevices();
            return GetDeviceCount();
        case kTitleMusic:
            return static_cast<int32_t>(TitleThemeChoices().size());
        case kTheme:
            return static_cast<int32_t>(ThemeManagerGetNumAvailableThemes());
        case kTitleSequence:
            return static_cast<int32_t>(TitleSequenceManager::GetCount()) + 1;
        case kScenarioPreviews:
            return static_cast<int32_t>(std::size(kScenarioPreviewNames));
        case kInspectionInterval:
            return kInspectionIntervalCount;
        case kAutosaveFrequency:
            return AUTOSAVE_NEVER + 1;
        default:
            return 0;
    }
}

extern "C" void OpenRCT2ChromeOptionChoiceName(int32_t key, int32_t index, char* out, size_t outLen)
{
    CopyOut({}, out, outLen);
    if (index < 0 || index >= OpenRCT2ChromeOptionChoiceCount(key))
        return;
    const auto i = static_cast<size_t>(index);
    std::string name;
    switch (key)
    {
        case kFullscreenMode:
            name = StringOf(kFullscreenModeNames[i]);
            break;
        case kResolution:
        {
            const auto& r = GetContext()->GetUiContext().GetFullscreenResolutions()[i];
            name = std::to_string(r.Width) + " \xC3\x97 " + std::to_string(r.Height);
            break;
        }
        case kDrawingEngine:
            name = StringOf(kDrawingEngineNames[i]);
            break;
        case kFrameRateLimit:
            name = StringOf(kFrameRateLimitNames[i]);
            break;
        case kVirtualFloor:
            name = StringOf(kVirtualFloorNames[i]);
            break;
        case kLanguage:
            name = LanguagesDescriptors[i + 1].native_name;
            break;
        case kCurrency:
            name = StringOf(CurrencyDescriptors[i].stringId);
            break;
        case kDistance:
            name = StringOf(kDistanceNames[i]);
            break;
        case kTemperature:
            name = StringOf(kTemperatureNames[i]);
            break;
        case kHeightLabels:
            name = StringOf(kHeightLabelNames[i]);
            break;
        case kDateFormat:
            name = StringOf(DateFormatStringIDs[i]);
            break;
        case kAudioDevice:
            name = GetDeviceName(index);
            break;
        case kTitleMusic:
            name = StringOf(TitleThemeChoices()[i].name);
            break;
        case kTheme:
            if (const utf8* theme = ThemeManagerGetAvailableThemeName(i); theme != nullptr)
                name = theme;
            break;
        case kTitleSequence:
            if (i < TitleSequenceManager::GetCount())
            {
                if (const utf8* seq = TitleSequenceManager::GetName(i); seq != nullptr)
                    name = seq;
            }
            else
            {
                name = StringOf(STR_TITLE_SEQUENCE_RANDOM);
            }
            break;
        case kScenarioPreviews:
            name = StringOf(kScenarioPreviewNames[i]);
            break;
        case kInspectionInterval:
            name = StringOf(kRideInspectionIntervalNames[i]);
            break;
        case kAutosaveFrequency:
            name = StringOf(kAutosaveNames[i]);
            break;
        default:
            break;
    }
    CopyOut(name, out, outLen);
}

extern "C" void OpenRCT2ChromeOptionGetText(int32_t key, char* out, size_t outLen)
{
    CopyOut({}, out, outLen);
    if (key == kRct1Path)
        CopyOut(Platform::StrDecompToPrecomp(Config::Get().general.rct1Path), out, outLen);
}

// The windows the classic Options and About windows open. They go through the
// engine, so the native-window hooks show the shared panels (or, on the Mac
// with the UI Lab set to classic, the classic window).
extern "C" void OpenRCT2ChromeOpenRelatedWindow(int32_t which)
{
    switch (which)
    {
        case 0:
            ContextOpenWindow(WindowClass::themes);
            break;
        case 1:
            // Classic: choosing "Custom currency" selects it, then opens the editor.
            SetCurrency(EnumValue(CurrencyType::custom));
            break;
        case 2:
            ContextOpenWindow(WindowClass::assetPacks);
            break;
        case 3:
            ContextOpenWindow(WindowClass::keyboardShortcutList);
            break;
        case 4:
            ContextOpenWindow(WindowClass::changelog);
            break;
        case 5:
            ContextOpenWindowView(WindowView::contributors);
            break;
        default:
            break;
    }
}
