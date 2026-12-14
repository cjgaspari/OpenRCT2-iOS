/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#include "ChromeActionRouter.h"

#include <algorithm>
#include <openrct2-ui/UiContext.h>
#include <openrct2-ui/interface/Chat.h>
#include <openrct2-ui/interface/InGameConsole.h>
#include <openrct2-ui/interface/Window.h>
#include <openrct2-ui/windows/Windows.h>
#include <openrct2/Cheats.h>
#include <openrct2/Context.h>
#include <openrct2/Game.h>
#include <openrct2/GameState.h>
#include <openrct2/OpenRCT2.h>
#include <openrct2/PlatformEnvironment.h>
#include <openrct2/actions/GameActionRunner.h>
#include <openrct2/actions/general/GameSetSpeedAction.h>
#include <openrct2/actions/general/LoadOrQuitAction.h>
#include <openrct2/actions/general/PauseToggleAction.h>
#include <openrct2/audio/Audio.h>
#include <openrct2/config/Config.h>
#include <openrct2/interface/Screenshot.h>
#include <openrct2/interface/Viewport.h>
#include <openrct2/interface/Window.h>
#include <openrct2/interface/WindowTypes.h>
#include <openrct2/management/NewsItem.h>
#include <openrct2/network/Network.h>
#include <openrct2/scenes/SceneManager.h>
#include <openrct2/scenes/editor/EditorScene.h>
#include <openrct2/ui/UiContext.h>
#include <openrct2/ui/WindowManager.h>
#include <openrct2/windows/Intent.h>
#include <string>

namespace OpenRCT2::Ui::Chrome
{
    namespace
    {
        // extra: -1 toggles, 0 off, otherwise on. switchOnClearsFlag is for
        // "show X" switches whose engine flag means "hide X".
        void ApplyViewportFlag(ViewportFlag flag, int32_t extra, bool switchOnClearsFlag)
        {
            auto* w = WindowGetMain();
            if (w == nullptr || w->viewport == nullptr)
            {
                return;
            }

            auto& flags = w->viewport->flags;
            if (extra < 0)
            {
                flags.flip(flag);
            }
            else if (switchOnClearsFlag)
            {
                flags.set(flag, extra == 0);
            }
            else
            {
                flags.set(flag, extra != 0);
            }
            w->invalidate();
        }

        void ApplyHeightMarks(int32_t extra)
        {
            auto* w = WindowGetMain();
            if (w == nullptr || w->viewport == nullptr)
            {
                return;
            }

            auto& flags = w->viewport->flags;
            bool on;
            if (extra < 0)
            {
                on = !flags.hasAny(ViewportFlag::landHeights, ViewportFlag::trackHeights, ViewportFlag::pathHeights);
            }
            else
            {
                on = extra != 0;
            }
            if (on)
            {
                flags.set(ViewportFlag::landHeights, ViewportFlag::trackHeights, ViewportFlag::pathHeights);
            }
            else
            {
                flags.unset(ViewportFlag::landHeights, ViewportFlag::trackHeights, ViewportFlag::pathHeights);
            }
            w->invalidate();
        }

        void SetGameSpeed(uint8_t speed)
        {
            if (speed != 8 && (speed < 1 || speed > 4))
            {
                speed = 1;
            }
            auto setSpeedAction = GameActions::GameSetSpeedAction(speed);
            GameActions::Execute(&setSpeedAction, getGameState());
        }

        void CycleGameSpeed()
        {
            uint8_t newSpeed = gGameSpeed + 1;
            if (newSpeed < 1 || newSpeed > 4)
            {
                newSpeed = 1;
            }
            SetGameSpeed(newSpeed);
        }

        void CentreOpenedWindow(WindowBase* w)
        {
            if (w == nullptr || w->classification == WindowClass::mainWindow)
            {
                return;
            }
            if (w->flags.hasAny(WindowFlag::stickToBack, WindowFlag::stickToFront))
            {
                return;
            }

            const int32_t screenWidth = ContextGetWidth();
            const int32_t screenHeight = ContextGetHeight();
            const int32_t x = std::clamp((screenWidth - w->width) / 2, 0, std::max(0, screenWidth - w->width));
            const int32_t y = std::clamp((screenHeight - w->height) / 2, 0, std::max(0, screenHeight - w->height));
            Windows::WindowSetPosition(*w, { x, y });
        }

        class Router
        {
        public:
            explicit Router(const ChromeRouterOptions& options)
                : _options(options)
            {
            }

            void Open(WindowClass cls)
            {
                auto* w = ContextOpenWindow(cls);
                if (_options.centreOpenedWindows)
                {
                    CentreOpenedWindow(w);
                }
            }

            void Centre(WindowClass cls)
            {
                if (!_options.centreOpenedWindows)
                {
                    return;
                }
                if (auto* windowMgr = GetWindowManager(); windowMgr != nullptr)
                {
                    CentreOpenedWindow(windowMgr->FindByClass(cls));
                }
            }

            void CancelToolForSave() const
            {
                if (_options.cancelToolBeforeSave)
                {
                    ToolCancel();
                }
            }

        private:
            const ChromeRouterOptions& _options;
        };

        void ToggleDebugPaint()
        {
            auto* windowMgr = GetWindowManager();
            if (windowMgr->FindByClass(WindowClass::debugPaint) == nullptr)
            {
                ContextOpenWindow(WindowClass::debugPaint);
            }
            else
            {
                windowMgr->CloseByClass(WindowClass::debugPaint);
            }
        }

        void RunTitleTool(int32_t tool)
        {
            // Matches TitleMenu.cpp's Game Tools dropdown rows.
            auto* sceneMgr = GetContext()->GetSceneManager();
            switch (tool)
            {
                case 0:
                    sceneMgr->setActiveScene(sceneMgr->getScenarioEditorScene());
                    break;
                case 1:
                {
                    auto* editorScene = static_cast<EditorScene*>(sceneMgr->getScenarioEditorScene());
                    editorScene->ConvertSaveToScenario();
                    break;
                }
                case 2:
                    sceneMgr->setActiveScene(sceneMgr->getTrackDesignerScene());
                    break;
                case 3:
                    sceneMgr->setActiveScene(sceneMgr->getTrackManagerScene());
                    break;
                case 4:
                {
                    auto& env = GetContext()->GetPlatformEnvironment();
                    GetContext()->GetUiContext().OpenFolder(env.GetDirectoryPath(DirBase::user));
                    break;
                }
                default:
                    break;
            }
        }

        void ToggleTransparentWater(int32_t extra)
        {
            auto& general = Config::Get().general;
            general.transparentWater = extra < 0 ? !general.transparentWater : extra != 0;
            Config::Save();
            if (auto* w = WindowGetMain(); w != nullptr)
            {
                w->invalidate();
            }
        }
    } // namespace

    bool IsChromeModalAction(ChromeAction action)
    {
        switch (action)
        {
            case ChromeAction::scenarioStart:
            case ChromeAction::scenarioCancel:
            case ChromeAction::scenarioSource:
            case ChromeAction::scenarioPreview:
            case ChromeAction::loadSaveSelect:
            case ChromeAction::loadSaveCancel:
            case ChromeAction::loadSaveCommit:
                return true;
            default:
                return false;
        }
    }

    bool ChromeViewToggleIsOn(ChromeAction action)
    {
        if (action == ChromeAction::viewTransparentWater)
        {
            return Config::Get().general.transparentWater;
        }

        auto* w = WindowGetMain();
        if (w == nullptr || w->viewport == nullptr)
        {
            return false;
        }
        const auto& flags = w->viewport->flags;
        switch (action)
        {
            case ChromeAction::viewUnderground:
                return flags.has(ViewportFlag::undergroundInside);
            case ChromeAction::viewSeeThroughRides:
                return flags.has(ViewportFlag::hideRides);
            case ChromeAction::viewSeeThroughScenery:
                return flags.has(ViewportFlag::hideScenery);
            case ChromeAction::viewGuests:
                return flags.has(ViewportFlag::hideGuests);
            case ChromeAction::viewStaff:
                return flags.has(ViewportFlag::hideStaff);
            case ChromeAction::viewPathIssues:
                return flags.has(ViewportFlag::highlightPathIssues);
            case ChromeAction::viewHeightMarks:
                return flags.hasAny(ViewportFlag::landHeights, ViewportFlag::trackHeights, ViewportFlag::pathHeights);
            case ChromeAction::viewHideBase:
                return flags.has(ViewportFlag::hideBase);
            case ChromeAction::viewHideVertical:
                return flags.has(ViewportFlag::hideVertical);
            case ChromeAction::viewHideVehicles:
                return flags.has(ViewportFlag::hideVehicles);
            case ChromeAction::viewHideVegetation:
                return flags.has(ViewportFlag::hideVegetation);
            case ChromeAction::viewHidePaths:
                return flags.has(ViewportFlag::hidePaths);
            case ChromeAction::viewHideSupports:
                return flags.has(ViewportFlag::hideSupports);
            case ChromeAction::viewLandHeights:
                return flags.has(ViewportFlag::landHeights);
            case ChromeAction::viewTrackHeights:
                return flags.has(ViewportFlag::trackHeights);
            case ChromeAction::viewPathHeights:
                return flags.has(ViewportFlag::pathHeights);
            case ChromeAction::viewClipToggle:
                return flags.has(ViewportFlag::clipView);
            default:
                return false;
        }
    }

    bool RouteChromeAction(ChromeAction action, int32_t extra, const ChromeRouterOptions& options)
    {
        using namespace OpenRCT2::Ui::Windows;

        Router router(options);
        auto& gameState = getGameState();
        switch (action)
        {
            // Build and park management.
            case ChromeAction::buildNewRide:
                router.Open(WindowClass::constructRide);
                break;
            case ChromeAction::trees:
                ToggleSceneryWindow();
                router.Centre(WindowClass::scenery);
                break;
            case ChromeAction::paths:
                ToggleFootpathWindow();
                router.Centre(WindowClass::footpath);
                break;
            case ChromeAction::land:
                ToggleLandWindow();
                router.Centre(WindowClass::land);
                break;
            case ChromeAction::water:
                ToggleWaterWindow();
                router.Centre(WindowClass::water);
                break;
            case ChromeAction::clearScenery:
                ToggleClearSceneryWindow();
                router.Centre(WindowClass::clearScenery);
                break;
            case ChromeAction::rideList:
                router.Open(WindowClass::rideList);
                break;
            case ChromeAction::parkInformation:
                router.Open(WindowClass::parkInformation);
                break;
            case ChromeAction::staffList:
                router.Open(WindowClass::staffList);
                break;
            case ChromeAction::guestList:
                router.Open(WindowClass::guestList);
                break;
            case ChromeAction::finances:
                router.Open(WindowClass::finances);
                break;
            case ChromeAction::research:
                router.Open(WindowClass::research);
                break;
            case ChromeAction::recentNews:
                router.Open(WindowClass::recentNews);
                break;
            case ChromeAction::map:
                router.Open(WindowClass::map);
                break;
            case ChromeAction::extraViewport:
                router.Open(WindowClass::viewport);
                break;
            case ChromeAction::mapGenerator:
                router.Open(WindowClass::mapgen);
                break;
            case ChromeAction::viewClipping:
                router.Open(WindowClass::viewClipping);
                break;
            case ChromeAction::transparency:
                router.Open(WindowClass::transparency);
                break;
            case ChromeAction::options:
                router.Open(WindowClass::options);
                break;
            case ChromeAction::about:
                router.Open(WindowClass::about);
                break;
            case ChromeAction::cheats:
                router.Open(WindowClass::cheats);
                break;
            case ChromeAction::tileInspector:
                router.Open(WindowClass::tileInspector);
                break;
            case ChromeAction::keyboardShortcuts:
                router.Open(WindowClass::keyboardShortcutList);
                break;

            // File.
            case ChromeAction::newGame:
            {
                auto loadOrQuitAction = GameActions::LoadOrQuitAction(
                    GameActions::LoadOrQuitModes::openSavePrompt, PromptMode::saveBeforeNewGame);
                GameActions::Execute(&loadOrQuitAction, gameState);
                break;
            }
            case ChromeAction::loadGamePrompt:
            {
                auto loadOrQuitAction = GameActions::LoadOrQuitAction(GameActions::LoadOrQuitModes::openSavePrompt);
                GameActions::Execute(&loadOrQuitAction, gameState);
                break;
            }
            case ChromeAction::loadGame:
            {
                auto intent = Intent(WindowClass::loadsave);
                intent.PutEnumExtra<LoadSaveAction>(INTENT_EXTRA_LOADSAVE_ACTION, LoadSaveAction::load);
                intent.PutEnumExtra<LoadSaveType>(INTENT_EXTRA_LOADSAVE_TYPE, LoadSaveType::park);
                ContextOpenIntent(&intent);
                break;
            }
            case ChromeAction::saveGame:
                router.CancelToolForSave();
                SaveGame();
                break;
            case ChromeAction::saveGameAs:
                router.CancelToolForSave();
                SaveGameAs();
                router.Centre(WindowClass::loadsave);
                break;
            case ChromeAction::screenshot:
                gScreenshotCountdown = 10;
                break;
            case ChromeAction::giantScreenshot:
                ScreenshotGiant();
                break;
            case ChromeAction::fileBugReport:
                GetContext()->GetUiContext().OpenURL(
                    "https://github.com/OpenRCT2/OpenRCT2/issues/new?assignees=&labels=bug&template=bug_report.yaml");
                break;
            case ChromeAction::quitToMenu:
            {
                if (auto* windowMgr = GetWindowManager(); windowMgr != nullptr)
                {
                    windowMgr->CloseByClass(WindowClass::manageTrackDesign);
                    windowMgr->CloseByClass(WindowClass::trackDeletePrompt);
                }
                auto loadOrQuitAction = GameActions::LoadOrQuitAction(
                    GameActions::LoadOrQuitModes::openSavePrompt, PromptMode::saveBeforeQuit);
                GameActions::Execute(&loadOrQuitAction, gameState);
                router.Centre(WindowClass::savePrompt);
                break;
            }
            case ChromeAction::exitGame:
                ContextQuit();
                break;

            // Playback and camera.
            case ChromeAction::pause:
                if (Network::GetMode() != Network::Mode::client)
                {
                    auto pauseToggleAction = GameActions::PauseToggleAction();
                    GameActions::Execute(&pauseToggleAction, gameState);
                }
                break;
            case ChromeAction::gameSpeed:
                if ((extra >= 1 && extra <= 4) || extra == 8)
                {
                    SetGameSpeed(static_cast<uint8_t>(extra));
                }
                else
                {
                    CycleGameSpeed();
                }
                break;
            case ChromeAction::toggleMute:
                Audio::ToggleAllSounds();
                break;
            case ChromeAction::zoomIn:
                if (auto* mainWindow = WindowGetMain(); mainWindow != nullptr)
                {
                    WindowZoomIn(*mainWindow, false);
                }
                break;
            case ChromeAction::zoomOut:
                if (auto* mainWindow = WindowGetMain(); mainWindow != nullptr)
                {
                    WindowZoomOut(*mainWindow, false);
                }
                break;
            case ChromeAction::rotateClockwise:
                ViewportRotateAll(1);
                break;
            case ChromeAction::rotateAntiClockwise:
                ViewportRotateAll(-1);
                break;

            // Viewport toggles.
            case ChromeAction::viewUnderground:
                ApplyViewportFlag(ViewportFlag::undergroundInside, extra, false);
                break;
            case ChromeAction::viewSeeThroughRides:
                ApplyViewportFlag(ViewportFlag::hideRides, extra, false);
                break;
            case ChromeAction::viewSeeThroughScenery:
                ApplyViewportFlag(ViewportFlag::hideScenery, extra, false);
                break;
            case ChromeAction::viewGuests:
                ApplyViewportFlag(ViewportFlag::hideGuests, extra, true);
                break;
            case ChromeAction::viewStaff:
                ApplyViewportFlag(ViewportFlag::hideStaff, extra, true);
                break;
            case ChromeAction::viewPathIssues:
                ApplyViewportFlag(ViewportFlag::highlightPathIssues, extra, false);
                break;
            case ChromeAction::viewHeightMarks:
                ApplyHeightMarks(extra);
                break;
            case ChromeAction::viewHideBase:
                ApplyViewportFlag(ViewportFlag::hideBase, extra, false);
                break;
            case ChromeAction::viewHideVertical:
                ApplyViewportFlag(ViewportFlag::hideVertical, extra, false);
                break;
            case ChromeAction::viewHideVehicles:
                ApplyViewportFlag(ViewportFlag::hideVehicles, extra, false);
                break;
            case ChromeAction::viewHideVegetation:
                ApplyViewportFlag(ViewportFlag::hideVegetation, extra, false);
                break;
            case ChromeAction::viewHidePaths:
                ApplyViewportFlag(ViewportFlag::hidePaths, extra, false);
                break;
            case ChromeAction::viewHideSupports:
                ApplyViewportFlag(ViewportFlag::hideSupports, extra, false);
                break;
            case ChromeAction::viewLandHeights:
                ApplyViewportFlag(ViewportFlag::landHeights, extra, false);
                break;
            case ChromeAction::viewTrackHeights:
                ApplyViewportFlag(ViewportFlag::trackHeights, extra, false);
                break;
            case ChromeAction::viewPathHeights:
                ApplyViewportFlag(ViewportFlag::pathHeights, extra, false);
                break;
            case ChromeAction::viewTransparentWater:
                ToggleTransparentWater(extra);
                break;
            case ChromeAction::viewClipToggle:
                if (GetWindowManager()->FindByClass(WindowClass::viewClipping) == nullptr)
                {
                    router.Open(WindowClass::viewClipping);
                }
                else
                {
                    ApplyViewportFlag(ViewportFlag::clipView, kChromeExtraToggle, false);
                }
                break;

            // Multiplayer and debug.
            case ChromeAction::network:
                if (extra == 1)
                {
                    Network::Reconnect();
                }
                else
                {
                    router.Open(WindowClass::multiplayer);
                }
                break;
            case ChromeAction::serverList:
#ifndef DISABLE_NETWORK
                router.Open(WindowClass::serverList);
#endif
                break;
            case ChromeAction::chat:
                if (ChatAvailable())
                {
                    ChatToggle();
                }
                break;
            case ChromeAction::console:
                GetInGameConsole().Open();
                break;
            case ChromeAction::debugPaint:
                ToggleDebugPaint();
                break;

            // Cheats menu.
            case ChromeAction::objectSelection:
                GetWindowManager()->CloseAll();
                ContextOpenWindow(WindowClass::editorObjectSelection);
                break;
            case ChromeAction::inventionList:
                router.Open(WindowClass::editorInventionList);
                break;
            case ChromeAction::scenarioOptions:
                router.Open(WindowClass::editorScenarioOptions);
                break;
            case ChromeAction::cheatSandboxMode:
                CheatsSet(CheatType::sandboxMode, !gameState.cheats.sandboxMode);
                break;
            case ChromeAction::cheatDisableClearance:
                CheatsSet(CheatType::disableClearanceChecks, !gameState.cheats.disableClearanceChecks);
                break;
            case ChromeAction::cheatDisableSupportLimits:
                CheatsSet(CheatType::disableSupportLimits, !gameState.cheats.disableSupportLimits);
                break;

            // Title and window management.
            case ChromeAction::titleTools:
                RunTitleTool(extra);
                break;
            case ChromeAction::closeTopWindow:
                GetWindowManager()->CloseTop();
                break;
            case ChromeAction::closeAllWindows:
                if (gLegacyScene != LegacyScene::scenarioEditor)
                {
                    GetWindowManager()->CloseAll();
                }
                else
                {
                    GetWindowManager()->CloseTop();
                }
                break;

            // News toast.
            case ChromeAction::newsSubject:
                if (auto* newsItem = gameState.park.newsItems.getActiveMessage();
                    newsItem != nullptr && !newsItem->isEmpty())
                {
                    News::OpenSubject(newsItem->type, static_cast<int32_t>(newsItem->assoc));
                }
                break;
            case ChromeAction::newsLocate:
                if (auto* newsItem = gameState.park.newsItems.getActiveMessage();
                    newsItem != nullptr && !newsItem->isEmpty())
                {
                    auto subjectLoc = News::GetSubjectLocation(newsItem->type, static_cast<int32_t>(newsItem->assoc));
                    auto* mainWindow = WindowGetMain();
                    if (subjectLoc.has_value() && mainWindow != nullptr)
                    {
                        WindowScrollToLocation(*mainWindow, subjectLoc.value());
                    }
                }
                break;

            case ChromeAction::none:
            case ChromeAction::scenarioStart:
            case ChromeAction::scenarioCancel:
            case ChromeAction::scenarioSource:
            case ChromeAction::scenarioPreview:
            case ChromeAction::loadSaveSelect:
            case ChromeAction::loadSaveCancel:
            case ChromeAction::loadSaveCommit:
            default:
                return false;
        }
        return true;
    }

    const char* ChromeActionLogName(ChromeAction action)
    {
        switch (action)
        {
            case ChromeAction::buildNewRide:
                return "build-ride";
            case ChromeAction::trees:
                return "trees";
            case ChromeAction::paths:
                return "paths";
            case ChromeAction::land:
                return "land";
            case ChromeAction::water:
                return "water";
            case ChromeAction::clearScenery:
                return "clear-scenery";
            case ChromeAction::rideList:
                return "ride-list";
            case ChromeAction::parkInformation:
                return "park-information";
            case ChromeAction::staffList:
                return "staff-list";
            case ChromeAction::guestList:
                return "guest-list";
            case ChromeAction::finances:
                return "finances";
            case ChromeAction::research:
                return "research";
            case ChromeAction::recentNews:
                return "recent-news";
            case ChromeAction::map:
                return "map";
            case ChromeAction::extraViewport:
                return "extra-viewport";
            case ChromeAction::viewClipping:
                return "view-clipping";
            case ChromeAction::transparency:
                return "transparency";
            case ChromeAction::saveGameAs:
                return "loadsave";
            case ChromeAction::options:
                return "options";
            case ChromeAction::about:
                return "about";
            case ChromeAction::cheats:
                return "cheats";
            case ChromeAction::tileInspector:
                return "tile-inspector";
            case ChromeAction::pause:
                return "pause";
            case ChromeAction::gameSpeed:
                return "game-speed";
            case ChromeAction::zoomIn:
                return "zoom-in";
            case ChromeAction::zoomOut:
                return "zoom-out";
            case ChromeAction::rotateClockwise:
                return "rotate";
            case ChromeAction::viewHeightMarks:
                return "view-height-marks";
            case ChromeAction::quitToMenu:
                return "quit-to-menu";
            case ChromeAction::scenarioStart:
                return "scenario-start";
            case ChromeAction::scenarioCancel:
                return "scenario-cancel";
            case ChromeAction::scenarioSource:
                return "scenario-source";
            case ChromeAction::scenarioPreview:
                return "scenario-preview";
            case ChromeAction::loadGame:
                return "load-game";
            case ChromeAction::newGame:
                return "new-game";
            case ChromeAction::loadGamePrompt:
                return "load-game-prompt";
            case ChromeAction::saveGame:
                return "save-game";
            case ChromeAction::screenshot:
                return "screenshot";
            case ChromeAction::giantScreenshot:
                return "giant-screenshot";
            case ChromeAction::fileBugReport:
                return "file-bug";
            case ChromeAction::exitGame:
                return "exit";
            case ChromeAction::toggleMute:
                return "mute";
            case ChromeAction::rotateAntiClockwise:
                return "rotate-anticlockwise";
            case ChromeAction::mapGenerator:
                return "map-generator";
            case ChromeAction::network:
                return "network";
            case ChromeAction::chat:
                return "chat";
            case ChromeAction::console:
                return "console";
            case ChromeAction::debugPaint:
                return "debug-paint";
            case ChromeAction::serverList:
                return "server-list";
            case ChromeAction::objectSelection:
                return "object-selection";
            case ChromeAction::inventionList:
                return "invention-list";
            case ChromeAction::scenarioOptions:
                return "scenario-options";
            case ChromeAction::cheatSandboxMode:
            case ChromeAction::cheatDisableClearance:
            case ChromeAction::cheatDisableSupportLimits:
                return "cheat-toggle";
            case ChromeAction::titleTools:
                return "title-tools";
            case ChromeAction::closeTopWindow:
                return "close-top-window";
            case ChromeAction::closeAllWindows:
                return "close-all-windows";
            case ChromeAction::keyboardShortcuts:
                return "keyboard-shortcuts";
            case ChromeAction::newsSubject:
                return "news-subject";
            case ChromeAction::newsLocate:
                return "news-locate";
            default:
                return "view-toggle";
        }
    }
} // namespace OpenRCT2::Ui::Chrome

extern "C" bool OpenRCT2ChromeViewToggleIsOn(int32_t code)
{
    using namespace OpenRCT2::Ui::Chrome;
    return ChromeViewToggleIsOn(ChromeActionFromCode(code));
}
