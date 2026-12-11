/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Data bridges and prompt flows for the native panels shared by the Mac and
 * iPhone/iPad chrome (ChromeKit `ChromePanels*.swift`). Moved from the Mac
 * MacNativeUI.mm so both platforms use one implementation.
 *****************************************************************************/

#include "ChromePanels.h"

#include <algorithm>
#include <cstdio>
#include <cstring>
#include <map>
#include <memory>
#include <openrct2-ui/UiContext.h>
#include <openrct2-ui/UiStringIds.h>
#include <openrct2-ui/input/ShortcutManager.h>
#include <openrct2-ui/interface/Theme.h>
#include <openrct2-ui/interface/Window.h>
#include <openrct2-ui/windows/Windows.h>
#include <openrct2/AssetPack.h>
#include <openrct2/AssetPackManager.h>
#include <openrct2/Cheats.h>
#include <openrct2/Context.h>
#include <openrct2/Game.h>
#include <openrct2/GameState.h>
#include <openrct2/OpenRCT2.h>
#include <openrct2/PlatformEnvironment.h>
#include <openrct2/Version.h>
#include <openrct2/actions/GameActionRunner.h>
#include <openrct2/actions/park/ParkMarketingAction.h>
#include <openrct2/actions/peep/StaffFireAction.h>
#include <openrct2/actions/ride/RideDemolishAction.h>
#include <openrct2/audio/Audio.h>
#include <openrct2/config/Config.h>
#include <openrct2/core/BitSet.hpp>
#include <openrct2/core/EnumUtils.hpp>
#include <openrct2/core/File.h>
#include <openrct2/drawing/Drawing.Screen.h>
#include <openrct2/drawing/Drawing.h>
#include <openrct2/entity/Peep.h>
#include <openrct2/interface/Viewport.h>
#include <openrct2/interface/ViewportFlags.h>
#include <openrct2/interface/Window.h>
#include <openrct2/interface/WindowClasses.h>
#include <openrct2/localisation/Currency.h>
#include <openrct2/localisation/Formatter.h>
#include <openrct2/localisation/Formatting.h>
#include <openrct2/localisation/Language.h>
#include <openrct2/localisation/Localisation.Date.h>
#include <openrct2/management/Marketing.h>
#include <openrct2/management/NewsItem.h>
#include <openrct2/network/Network.h>
#include <openrct2/object/ObjectManager.h>
#include <openrct2/paint/Paint.h>
#include <openrct2/rct12/RCT12.h>
#include <openrct2/ride/Ride.h>
#include <openrct2/ride/RideData.h>
#include <openrct2/ride/RideManager.hpp>
#include <openrct2/ride/ShopItem.h>
#include <openrct2/ui/WindowManager.h>
#include <openrct2/windows/Intent.h>
#include <openrct2/world/Map.h>
#include <pthread.h>
#include <string>
#include <utility>
#include <vector>

#if defined(__APPLE__) && defined(__MACH__)
    #include <TargetConditionals.h>
#endif

using namespace OpenRCT2;
using namespace OpenRCT2::Ui;
using namespace OpenRCT2::Ui::Windows;

// Swift side (ChromeKit ChromePanelBridges.swift): the registered presenter.
extern "C" bool OpenRCT2ChromePanelShow(int32_t kind, int32_t arg, const char* text, const char* detail);
extern "C" void OpenRCT2ChromePanelProgress(int32_t kind, uint32_t current, uint32_t total);
extern "C" void OpenRCT2ChromePanelClose(int32_t kind);
extern "C" bool OpenRCT2ChromePromptShow(
    int32_t promptId, bool isTextInput, const char* title, const char* message, const char* button0,
    const char* button1, const char* button2, const char* initial, int32_t maxLength);

#if defined(__APPLE__) && defined(__MACH__) && (TARGET_OS_OSX || TARGET_OS_IOS)
// UI Lab (ChromeKit ChromeInterfacePrefs.swift): each native surface can fall
// back to the classic window, on the Mac and iPhone/iPad alike.
extern "C" bool OpenRCT2ChromeUINativeEnabled(const char* surfaceId);
#endif

bool OpenRCT2::Ui::Chrome::NativeSurfaceEnabled([[maybe_unused]] const char* surfaceId)
{
#if defined(__APPLE__) && defined(__MACH__) && (TARGET_OS_OSX || TARGET_OS_IOS)
    return surfaceId == nullptr || OpenRCT2ChromeUINativeEnabled(surfaceId);
#else
    return true;
#endif
}

namespace
{

    bool IsMainThread()
    {
        return pthread_main_np() != 0;
    }

    void CopyOut(const std::string& value, char* out, size_t outLen)
    {
        if (out == nullptr || outLen == 0)
            return;
        std::snprintf(out, outLen, "%s", value.c_str());
    }

    // Plain text for SwiftUI: strip formatting codes and leftover {TAGS}.
    std::string PlainText(std::string_view text)
    {
        auto s = RCT12RemoveFormattingUTF8(text);
        for (;;)
        {
            const auto start = s.find('{');
            if (start == std::string::npos)
                break;
            const auto end = s.find('}', start);
            if (end == std::string::npos)
                break;
            s.erase(start, end - start + 1);
        }
        for (;;)
        {
            const auto pos = s.find("NEWLINE");
            if (pos == std::string::npos)
                break;
            s.replace(pos, 7, "\n");
        }
        return s;
    }

    void PauseForModal()
    {
        if (Network::GetMode() == Network::Mode::none)
        {
            gGamePaused |= GAME_PAUSED_MODAL;
            Audio::StopAll();
        }
    }

    void UnpauseAfterModal()
    {
        if (Network::GetMode() == Network::Mode::none)
        {
            gGamePaused &= ~GAME_PAUSED_MODAL;
            Audio::Resume();
        }
    }

    // ---------------------------------------------------------------------
    // Prompts
    // ---------------------------------------------------------------------

    struct PendingPrompt
    {
        bool pauseForModal{};
        std::function<void(int32_t, std::string)> onAnswer;
    };

    struct PromptAnswer
    {
        int32_t id{};
        int32_t choice{};
        std::string text;
    };

    int32_t gNextPromptId = 1;
    std::map<int32_t, PendingPrompt> gPendingPrompts;
    std::vector<PromptAnswer> gPromptAnswers;

    bool ShowPrompt(
        bool isTextInput, std::string_view title, std::string_view message, std::string_view button0,
        std::string_view button1, std::string_view button2, std::string_view initial, size_t maxLength,
        bool pauseForModal, std::function<void(int32_t, std::string)> onAnswer)
    {
        const int32_t id = gNextPromptId++;
        gPendingPrompts[id] = PendingPrompt{ pauseForModal, std::move(onAnswer) };
        if (pauseForModal)
            PauseForModal();

        const std::string t(title), m(message), b0(button0), b1(button1), b2(button2), init(initial);
        const bool shown = OpenRCT2ChromePromptShow(
            id, isTextInput, t.c_str(), m.c_str(), b0.c_str(), b1.empty() ? nullptr : b1.c_str(),
            b2.empty() ? nullptr : b2.c_str(), init.c_str(), static_cast<int32_t>(std::min<size_t>(maxLength, INT32_MAX)));
        if (!shown)
        {
            gPendingPrompts.erase(id);
            if (pauseForModal)
                UnpauseAfterModal();
            return false;
        }
        // The Mac answers synchronously (NSAlert runModal): run it now, as before.
        Chrome::DrainPanelPrompts();
        return true;
    }

    // ---------------------------------------------------------------------
    // Progress / network status
    // ---------------------------------------------------------------------

    bool gProgressActive = false;
    bool gNetworkStatusActive = false;

    // ---------------------------------------------------------------------
    // Debug paint and transparency
    // ---------------------------------------------------------------------

    enum ChromeDebugPaintFlag : int32_t
    {
        DebugPaint_WidePaths = 0,
        DebugPaint_BlockedTiles = 1,
        DebugPaint_SegmentHeights = 2,
        DebugPaint_BoundBoxes = 3,
        DebugPaint_DirtyVisuals = 4,
        DebugPaint_StableSort = 5,
        DebugPaint_ForceRedraw = 6,
    };

    constexpr uint32_t ViewportBit(ViewportFlag flag)
    {
        return static_cast<uint32_t>(EnumToFlag(flag));
    }

    constexpr uint32_t kVpClipView = ViewportBit(ViewportFlag::clipView);
    constexpr uint32_t kVpClipViewSeeThrough = ViewportBit(ViewportFlag::clipViewSeeThrough);
    constexpr uint32_t kVpHideGuests = ViewportBit(ViewportFlag::hideGuests);
    constexpr uint32_t kVpHidePaths = ViewportBit(ViewportFlag::hidePaths);
    constexpr uint32_t kVpHideRides = ViewportBit(ViewportFlag::hideRides);
    constexpr uint32_t kVpHideScenery = ViewportBit(ViewportFlag::hideScenery);
    constexpr uint32_t kVpHideStaff = ViewportBit(ViewportFlag::hideStaff);
    constexpr uint32_t kVpHideSupports = ViewportBit(ViewportFlag::hideSupports);
    constexpr uint32_t kVpHideVegetation = ViewportBit(ViewportFlag::hideVegetation);
    constexpr uint32_t kVpHideVehicles = ViewportBit(ViewportFlag::hideVehicles);
    constexpr uint32_t kVpInvisiblePaths = ViewportBit(ViewportFlag::invisiblePaths);
    constexpr uint32_t kVpInvisibleRides = ViewportBit(ViewportFlag::invisibleRides);
    constexpr uint32_t kVpInvisibleScenery = ViewportBit(ViewportFlag::invisibleScenery);
    constexpr uint32_t kVpInvisibleSupports = ViewportBit(ViewportFlag::invisibleSupports);
    constexpr uint32_t kVpInvisibleVegetation = ViewportBit(ViewportFlag::invisibleVegetation);
    constexpr uint32_t kVpInvisibleVehicles = ViewportBit(ViewportFlag::invisibleVehicles);

    // Transparency bits as seen by Swift (TransparencyPanel rows).
    constexpr std::pair<uint32_t, uint32_t> kTransparencyBits[] = {
        { 1u << 0, kVpHideVegetation },      { 1u << 1, kVpHideScenery },
        { 1u << 2, kVpHidePaths },           { 1u << 3, kVpHideRides },
        { 1u << 4, kVpHideVehicles },        { 1u << 5, kVpHideSupports },
        { 1u << 6, kVpHideGuests },          { 1u << 7, kVpHideStaff },
        { 1u << 8, kVpInvisibleVegetation }, { 1u << 9, kVpInvisibleScenery },
        { 1u << 10, kVpInvisiblePaths },     { 1u << 11, kVpInvisibleRides },
        { 1u << 12, kVpInvisibleVehicles },  { 1u << 13, kVpInvisibleSupports },
    };

    uint32_t SeeThroughCompanion(uint32_t invisibleFlag)
    {
        switch (invisibleFlag)
        {
            case kVpInvisibleVegetation:
                return kVpHideVegetation;
            case kVpInvisibleScenery:
                return kVpHideScenery;
            case kVpInvisiblePaths:
                return kVpHidePaths;
            case kVpInvisibleRides:
                return kVpHideRides;
            case kVpInvisibleVehicles:
                return kVpHideVehicles;
            case kVpInvisibleSupports:
                return kVpHideSupports;
            default:
                return 0;
        }
    }

    // ---------------------------------------------------------------------
    // Config bools (Options panel). Keys mirror Swift ChromeConfigKey.
    // ---------------------------------------------------------------------

    bool* ConfigBoolPtr(int32_t key)
    {
        auto& cfg = Config::Get();
        switch (key)
        {
            case 0:
                return &cfg.general.uncapFPS;
            case 1:
                return &cfg.general.useVSync;
            case 2:
                return &cfg.general.showFPS;
            case 3:
                return &cfg.general.landscapeSmoothing;
            case 4:
                return &cfg.general.alwaysShowGridlines;
            case 5:
                return &cfg.general.dayNightCycle;
            case 6:
                return &cfg.general.enableLightFx;
            case 7:
                return &cfg.general.renderWeatherEffects;
            case 8:
                return &cfg.general.renderWeatherGloom;
            case 9:
                return &cfg.general.transparentWater;
            case 10:
                return &cfg.general.showGuestPurchases;
            case 11:
                return &cfg.general.edgeScrolling;
            case 12:
                return &cfg.general.invertViewportDrag;
            case 13:
                return &cfg.general.zoomToCursor;
            case 14:
                return &cfg.general.trapCursor;
            case 15:
                return &cfg.interface.toolbarShowFinances;
            case 16:
                return &cfg.interface.toolbarShowResearch;
            case 17:
                return &cfg.interface.toolbarShowCheats;
            case 18:
                return &cfg.interface.toolbarShowNews;
            case 19:
                return &cfg.interface.toolbarShowMute;
            case 20:
                return &cfg.interface.toolbarShowChat;
            case 21:
                return &cfg.interface.toolbarShowZoom;
            case 22:
                return &cfg.sound.masterSoundEnabled;
            case 23:
                return &cfg.sound.soundEnabled;
            case 24:
                return &cfg.sound.rideMusicEnabled;
            case 25:
                return &cfg.sound.audioFocus;
            case 26:
                return &cfg.general.debuggingTools;
            case 27:
                return &cfg.general.autoStaffPlacement;
            case 28:
                return &cfg.general.autoOpenShops;
            case 29:
                return &cfg.general.showRealNamesOfGuests;
            case 30:
                return &cfg.general.showRealNamesOfStaff;
            case 31:
                return &cfg.general.confirmationPrompt;
            case 32:
                return &cfg.general.allowEarlyCompletion;
            case 33:
                return &cfg.interface.toolbarShowRotateAnticlockwise;
            default:
                return nullptr;
        }
    }

    bool CheatStateGet(CheatType type)
    {
        const auto& c = getGameState().cheats;
        switch (type)
        {
            case CheatType::sandboxMode:
                return c.sandboxMode;
            case CheatType::disableClearanceChecks:
                return c.disableClearanceChecks;
            case CheatType::disableSupportLimits:
                return c.disableSupportLimits;
            case CheatType::showAllOperatingModes:
                return c.showAllOperatingModes;
            case CheatType::showVehiclesFromOtherTrackTypes:
                return c.showVehiclesFromOtherTrackTypes;
            case CheatType::disableTrainLengthLimit:
                return c.disableTrainLengthLimit;
            case CheatType::enableChainLiftOnAllTrack:
                return c.enableChainLiftOnAllTrack;
            case CheatType::disableBrakesFailure:
                return c.disableBrakesFailure;
            case CheatType::disableAllBreakdowns:
                return c.disableAllBreakdowns;
            case CheatType::buildInPauseMode:
                return c.buildInPauseMode;
            case CheatType::ignoreRideIntensity:
                return c.ignoreRideIntensity;
            case CheatType::disableVandalism:
                return c.disableVandalism;
            case CheatType::disableLittering:
                return c.disableLittering;
            case CheatType::noMoney:
                return getGameState().park.flags.has(ParkFlag::noMoney);
            case CheatType::freezeWeather:
                return c.freezeWeather;
            case CheatType::neverendingMarketing:
                return c.neverendingMarketing;
            case CheatType::allowArbitraryRideTypeChanges:
                return c.allowArbitraryRideTypeChanges;
            case CheatType::disableRideValueAging:
                return c.disableRideValueAging;
            case CheatType::ignoreResearchStatus:
                return c.ignoreResearchStatus;
            case CheatType::enableAllDrawableTrackPieces:
                return c.enableAllDrawableTrackPieces;
            case CheatType::allowTrackPlaceInvalidHeights:
                return c.allowTrackPlaceInvalidHeights;
            case CheatType::allowRegularPathAsQueue:
                return c.allowRegularPathAsQueue;
            case CheatType::allowSpecialColourSchemes:
                return c.allowSpecialColourSchemes;
            case CheatType::ignorePrice:
                return c.ignorePrice;
            case CheatType::disableGrassGrowing:
                return c.disableGrassGrowing;
            case CheatType::disablePlantAging:
                return c.disablePlantAging;
            case CheatType::makeDestructible:
                return c.makeAllDestructible;
            default:
                return false;
        }
    }

    // ---------------------------------------------------------------------
    // Shortcuts, campaigns, news
    // ---------------------------------------------------------------------

    std::vector<std::string> gShortcutIds;

    void ShortcutRebuildIndex()
    {
        gShortcutIds.clear();
        auto& mgr = GetShortcutManager();
        for (auto& pair : mgr.shortcuts)
        {
            gShortcutIds.emplace_back(pair.second.id);
        }
        std::sort(gShortcutIds.begin(), gShortcutIds.end());
    }

    const RegisteredShortcut* ShortcutAt(int32_t index)
    {
        if (index < 0 || static_cast<size_t>(index) >= gShortcutIds.size())
            return nullptr;
        return GetShortcutManager().getShortcut(gShortcutIds[static_cast<size_t>(index)]);
    }

    std::vector<RideId> gCampaignRides;
    std::vector<ShopItem> gCampaignShops;
    int16_t gCampaignType = -1;

    bool CampaignIsParkWide(int16_t campaignType)
    {
        return campaignType == ADVERTISING_CAMPAIGN_PARK_ENTRY_FREE
            || campaignType == ADVERTISING_CAMPAIGN_PARK_ENTRY_HALF_PRICE || campaignType == ADVERTISING_CAMPAIGN_PARK;
    }

    void CampaignRebuildTargets(int16_t campaignType)
    {
        gCampaignType = campaignType;
        gCampaignRides.clear();
        gCampaignShops.clear();
        const auto& gameState = getGameState();
        if (campaignType == ADVERTISING_CAMPAIGN_FOOD_OR_DRINK_FREE)
        {
            OpenRCT2::BitSet<EnumValue(ShopItem::count)> items = {};
            for (auto& curRide : RideManager(gameState))
            {
                auto* rideEntry = curRide.getRideEntry();
                if (rideEntry != nullptr && curRide.status == RideStatus::open)
                {
                    for (const auto itemType : rideEntry->shop_item)
                    {
                        if (itemType != ShopItem::none && GetShopItemDescriptor(itemType).IsFoodOrDrink())
                            items[EnumValue(itemType)] = true;
                    }
                }
            }
            for (auto i = 0; i < EnumValue(ShopItem::count); i++)
            {
                if (items[i])
                    gCampaignShops.push_back(static_cast<ShopItem>(i));
            }
            return;
        }

        for (const auto& curRide : RideManager(gameState))
        {
            if (curRide.status != RideStatus::open)
                continue;
            const auto& rtd = curRide.getRideTypeDescriptor();
            if (rtd.flags.has(RtdFlag::isShopOrFacility) || rtd.flags.has(RtdFlag::sellsFood)
                || rtd.flags.has(RtdFlag::sellsDrinks) || rtd.specialType == RtdSpecialType::toilet)
                continue;
            gCampaignRides.push_back(curRide.id);
        }
    }

    struct NewsRow
    {
        std::string date;
        std::string text;
        News::ItemType type{};
        uint32_t assoc{};
        bool hasSubject{};
        bool hasLocation{};
    };

    std::vector<NewsRow> gNewsRows;

    void NewsRebuild()
    {
        gNewsRows.clear();
        for (const auto& newsItem : getGameState().park.newsItems.archive)
        {
            NewsRow row;
            Formatter ft;
            if (newsItem.day >= 1 && newsItem.day <= 31)
            {
                ft.Add<StringId>(DateDayNames[newsItem.day - 1]);
                ft.Add<StringId>(DateGameMonthNames[DateGetMonth(newsItem.monthYear)]);
                row.date = PlainText(FormatStringIDLegacy(STR_NEWS_DATE_FORMAT, ft.Data()));
            }
            row.text = PlainText(newsItem.text);
            row.type = newsItem.type;
            row.assoc = newsItem.assoc;
            row.hasSubject = newsItem.typeHasSubject() && !newsItem.hasButton();
            row.hasLocation = newsItem.typeHasLocation() && !newsItem.hasButton();
            gNewsRows.push_back(std::move(row));
        }
    }

    const NewsRow* NewsAt(int32_t index)
    {
        if (index < 0 || static_cast<size_t>(index) >= gNewsRows.size())
            return nullptr;
        return &gNewsRows[static_cast<size_t>(index)];
    }

    // Save prompt "Save" path: continue the load/quit once the save succeeds,
    // as SavePrompt.cpp's WindowSavePromptCallback does.
    void SavePromptSaveCallback(ModalResult result, [[maybe_unused]] const utf8* path)
    {
        if (result == ModalResult::ok)
        {
            GameLoadOrQuitNoSavePrompt();
        }
    }
} // namespace

namespace OpenRCT2::Ui::Chrome
{
    bool PresentPanel(ChromePanelKind kind, const char* surfaceId, int32_t arg, std::string_view text, std::string_view detail)
    {
        if (!NativeSurfaceEnabled(surfaceId))
            return false;
        switch (kind)
        {
            case ChromePanelKind::shortcutKeys:
                ShortcutRebuildIndex();
                break;
            case ChromePanelKind::newCampaign:
                CampaignRebuildTargets(static_cast<int16_t>(arg));
                break;
            case ChromePanelKind::recentNews:
                if (!IsMainThread())
                    return false;
                NewsRebuild();
                break;
            default:
                break;
        }
        const std::string textCopy(text);
        const std::string detailCopy(detail);
        const bool shown = OpenRCT2ChromePanelShow(static_cast<int32_t>(kind), arg, textCopy.c_str(), detailCopy.c_str());
        std::fprintf(
            stderr, "[OpenRCT2Chrome] native panel %s kind=%d mainThread=%d shown=%d\n",
            surfaceId != nullptr ? surfaceId : "-", static_cast<int>(kind), IsMainThread() ? 1 : 0, shown ? 1 : 0);
        return shown;
    }

    bool PresentPanelForWindowClass(WindowClass cls)
    {
        switch (cls)
        {
            case WindowClass::about:
                return PresentPanel(ChromePanelKind::about, "about");
            case WindowClass::assetPacks:
                return PresentPanel(ChromePanelKind::assetPacks, "assetPacks");
            case WindowClass::cheats:
                return PresentPanel(ChromePanelKind::cheats, "cheats");
            case WindowClass::customCurrencyConfig:
                return PresentPanel(ChromePanelKind::customCurrency, "customCurrency");
            case WindowClass::debugPaint:
                return PresentPanel(ChromePanelKind::debugPaint, "debugPaint");
            case WindowClass::recentNews:
                return PresentPanel(ChromePanelKind::recentNews, "news");
            case WindowClass::options:
                return PresentPanel(ChromePanelKind::options, "options");
            case WindowClass::savePrompt:
                return PromptSaveBeforeLoadOrQuit();
            case WindowClass::keyboardShortcutList:
                return PresentPanel(ChromePanelKind::shortcutKeys, "shortcuts");
            case WindowClass::themes:
                return PresentPanel(ChromePanelKind::themes, "themes");
            case WindowClass::transparency:
                return PresentPanel(ChromePanelKind::transparency, "transparency");
            case WindowClass::viewClipping:
                return PresentPanel(ChromePanelKind::viewClipping, "viewClipping");
            default:
                return false;
        }
    }

    bool ProgressOpen(std::string_view text)
    {
        // Progress often opens from JobPool workers during load; SwiftUI needs
        // the main thread, so the classic engine window stays off it.
        if (!IsMainThread())
            return false;
        if (!NativeSurfaceEnabled("progress"))
            return false;
        NetworkStatusClose();
        gProgressActive = PresentPanel(ChromePanelKind::progress, nullptr, 0, text.empty() ? "Working…" : text);
        return gProgressActive;
    }

    void ProgressSet(uint32_t current, uint32_t total)
    {
        if (!gProgressActive || !IsMainThread())
            return;
        OpenRCT2ChromePanelProgress(static_cast<int32_t>(ChromePanelKind::progress), current, total);
    }

    void ProgressClose()
    {
        if (!gProgressActive || !IsMainThread())
            return;
        OpenRCT2ChromePanelClose(static_cast<int32_t>(ChromePanelKind::progress));
        gProgressActive = false;
    }

    bool NetworkStatusOpen(std::string_view text)
    {
        if (!NativeSurfaceEnabled("networkStatus"))
            return false;
        if (!IsMainThread())
            return false;
        ProgressClose();
        gNetworkStatusActive = PresentPanel(ChromePanelKind::networkStatus, nullptr, 0, text);
        return gNetworkStatusActive;
    }

    void NetworkStatusClose()
    {
        if (!gNetworkStatusActive || !IsMainThread())
            return;
        OpenRCT2ChromePanelClose(static_cast<int32_t>(ChromePanelKind::networkStatus));
        gNetworkStatusActive = false;
    }

    bool PromptConfirm(
        std::string_view title, std::string_view message, std::string_view button0, std::string_view button1,
        std::string_view button2, bool pauseForModal, std::function<void(int32_t choice)> onChoice)
    {
        return ShowPrompt(
            false, title, message, button0, button1, button2, {}, 0, pauseForModal,
            [onChoice = std::move(onChoice)](int32_t choice, const std::string&) {
                if (onChoice)
                    onChoice(choice);
            });
    }

    bool PromptText(
        std::string_view title, std::string_view message, std::string_view initial, size_t maxLength,
        std::function<void(bool ok, std::string text)> onDone)
    {
        return ShowPrompt(
            true, title.empty() ? std::string_view("Enter Text") : title, message, "OK", "Cancel", {}, initial, maxLength,
            false, [onDone = std::move(onDone), maxLength](int32_t choice, std::string text) {
                if (!onDone)
                    return;
                if (choice != 0)
                {
                    onDone(false, {});
                    return;
                }
                if (maxLength > 0 && text.size() > maxLength)
                {
                    // Cut at a UTF-8 character boundary.
                    size_t length = maxLength;
                    while (length > 0 && (static_cast<unsigned char>(text[length]) & 0xC0) == 0x80)
                        length--;
                    text.resize(length);
                }
                onDone(true, std::move(text));
            });
    }

    void DrainPanelPrompts()
    {
        while (!gPromptAnswers.empty())
        {
            auto answers = std::move(gPromptAnswers);
            gPromptAnswers.clear();
            for (auto& answer : answers)
            {
                auto it = gPendingPrompts.find(answer.id);
                if (it == gPendingPrompts.end())
                    continue;
                auto pending = std::move(it->second);
                gPendingPrompts.erase(it);
                if (pending.pauseForModal)
                    UnpauseAfterModal();
                if (pending.onAnswer)
                    pending.onAnswer(answer.choice, std::move(answer.text));
            }
        }
    }

    bool PromptSaveBeforeLoadOrQuit()
    {
        if (!NativeSurfaceEnabled("alerts"))
            return false;

        if (isInTrackDesignerOrManager())
        {
            return PromptConfirm(
                "Quit OpenRCT2", "Are you sure you want to quit?", "OK", "Cancel", {}, true, [](int32_t choice) {
                    if (choice == 0)
                        GameLoadOrQuitNoSavePrompt();
                });
        }

        return PromptConfirm(
            "Save Game", "Do you want to save the game before continuing?", "Save", "Don't Save", "Cancel", true,
            [](int32_t choice) {
                if (choice == 0)
                {
                    std::unique_ptr<Intent> intent;
                    if (isInEditorMode())
                    {
                        intent = std::make_unique<Intent>(WindowClass::loadsave);
                        intent->PutEnumExtra<LoadSaveAction>(INTENT_EXTRA_LOADSAVE_ACTION, LoadSaveAction::save);
                        intent->PutEnumExtra<LoadSaveType>(INTENT_EXTRA_LOADSAVE_TYPE, LoadSaveType::landscape);
                        intent->PutExtra(INTENT_EXTRA_PATH, getGameState().scenarioOptions.name);
                    }
                    else
                    {
                        intent = CreateSaveGameAsIntent();
                    }
                    intent->PutExtra(INTENT_EXTRA_CALLBACK, reinterpret_cast<CloseCallback>(SavePromptSaveCallback));
                    ContextOpenIntent(intent.get());
                }
                else if (choice == 1)
                {
                    GameLoadOrQuitNoSavePrompt();
                }
            });
    }

    bool PromptFireStaff(uint16_t peepId)
    {
        if (!NativeSurfaceEnabled("alerts"))
            return false;
        auto* peep = getGameState().entities.tryGetEntity<Peep>(EntityId::FromUnderlying(peepId));
        if (peep == nullptr)
            return false;

        const char* name = (peep->name != nullptr && peep->name[0] != '\0') ? peep->name : "this staff member";
        char message[256];
        std::snprintf(message, sizeof(message), "Are you sure you want to fire %s?", name);
        return PromptConfirm("Sack Staff", message, "Yes", "Cancel", {}, true, [peepId](int32_t choice) {
            if (choice != 0)
                return;
            // Re-find the staff member: the answer can arrive later on iOS.
            if (getGameState().entities.tryGetEntity<Peep>(EntityId::FromUnderlying(peepId)) == nullptr)
                return;
            auto action = GameActions::StaffFireAction(EntityId::FromUnderlying(peepId));
            GameActions::Execute(&action, getGameState());
        });
    }

    bool PromptDemolishRide(uint16_t rideId, bool refurbish)
    {
        if (!NativeSurfaceEnabled("alerts"))
            return false;
        auto* ride = GetRide(RideId::FromUnderlying(rideId));
        if (ride == nullptr)
            return false;

        // Classic uses STR_* + formatNameTo; English stand-in keeps 1:1 actions.
        const char* name = !ride->customName.empty() ? ride->customName.c_str() : "this ride";
        char message[256];
        std::snprintf(message, sizeof(message), refurbish ? "Refurbish %s?" : "Demolish %s?", name);
        return PromptConfirm(
            refurbish ? "Refurbish Ride" : "Demolish Ride", message, refurbish ? "Refurbish" : "Demolish", "Cancel", {},
            true, [rideId, refurbish](int32_t choice) {
                if (choice != 0 || GetRide(RideId::FromUnderlying(rideId)) == nullptr)
                    return;
                auto action = GameActions::RideDemolishAction(
                    RideId::FromUnderlying(rideId),
                    refurbish ? GameActions::RideModifyType::renew : GameActions::RideModifyType::demolish);
                GameActions::Execute(&action, getGameState());
            });
    }
} // namespace OpenRCT2::Ui::Chrome

// ---------------------------------------------------------------------------
// C bridges for the ChromeKit panel views (Swift @_silgen_name).
// ---------------------------------------------------------------------------

extern "C" void OpenRCT2ChromePromptResolve(int32_t promptId, int32_t choice, const char* text)
{
    gPromptAnswers.push_back(PromptAnswer{ promptId, choice, text != nullptr ? std::string(text) : std::string() });
}

extern "C" void OpenRCT2ChromeVersionString(char* out, size_t outLen)
{
    CopyOut(gVersionInfoFull, out, outLen);
}

// Debug paint

extern "C" bool OpenRCT2ChromeDebugPaintGet(int32_t flag)
{
    switch (flag)
    {
        case DebugPaint_WidePaths:
            return gPaintWidePathsAsGhost;
        case DebugPaint_BlockedTiles:
            return gPaintBlockedTiles;
        case DebugPaint_SegmentHeights:
            return gShowSupportSegmentHeights;
        case DebugPaint_BoundBoxes:
            return gPaintBoundingBoxes;
        case DebugPaint_DirtyVisuals:
            return gShowDirtyVisuals;
        case DebugPaint_StableSort:
            return gPaintStableSort;
        case DebugPaint_ForceRedraw:
            return gPaintForceRedraw;
        default:
            return false;
    }
}

extern "C" void OpenRCT2ChromeDebugPaintSet(int32_t flag, bool value)
{
    switch (flag)
    {
        case DebugPaint_WidePaths:
            gPaintWidePathsAsGhost = value;
            break;
        case DebugPaint_BlockedTiles:
            gPaintBlockedTiles = value;
            break;
        case DebugPaint_SegmentHeights:
            gShowSupportSegmentHeights = value;
            break;
        case DebugPaint_BoundBoxes:
            gPaintBoundingBoxes = value;
            break;
        case DebugPaint_DirtyVisuals:
            gShowDirtyVisuals = value;
            break;
        case DebugPaint_StableSort:
            gPaintStableSort = value;
            break;
        case DebugPaint_ForceRedraw:
            gPaintForceRedraw = value;
            break;
        default:
            return;
    }
    OpenRCT2::Drawing::GfxInvalidateScreen();
}

// Transparency

extern "C" uint32_t OpenRCT2ChromeTransparencyGet(void)
{
    auto* w = WindowGetMain();
    if (w == nullptr || w->viewport == nullptr)
        return 0;
    uint32_t out = 0;
    for (const auto& [bit, viewportFlag] : kTransparencyBits)
    {
        if (w->viewport->flags.holder & viewportFlag)
            out |= bit;
    }
    return out;
}

extern "C" void OpenRCT2ChromeTransparencyToggle(uint32_t flag)
{
    auto* w = WindowGetMain();
    if (w == nullptr || w->viewport == nullptr)
        return;

    uint32_t vpFlag = 0;
    for (const auto& [bit, viewportFlag] : kTransparencyBits)
    {
        if (bit == flag)
            vpFlag = viewportFlag;
    }
    if (vpFlag == 0)
        return;

    uint32_t wflags = w->viewport->flags.holder;
    wflags ^= vpFlag;
    // Invisible toggles also turn on see-through (TransparencyWindow::ToggleTransparency).
    if (const uint32_t companion = SeeThroughCompanion(vpFlag); companion != 0 && (wflags & vpFlag))
        wflags |= companion;

    if (w->viewport->flags.holder == wflags)
        return;

    w->viewport->flags.holder = wflags;
    w->invalidate();

    Config::Get().general.invisibleRides = wflags & kVpInvisibleRides;
    Config::Get().general.invisibleVehicles = wflags & kVpInvisibleVehicles;
    Config::Get().general.invisibleScenery = wflags & kVpInvisibleScenery;
    Config::Get().general.invisibleTrees = wflags & kVpInvisibleVegetation;
    Config::Get().general.invisiblePaths = wflags & kVpInvisiblePaths;
    Config::Get().general.invisibleSupports = wflags & kVpInvisibleSupports;
    Config::Save();
}

// Custom currency

extern "C" int32_t OpenRCT2ChromeCustomCurrencyGetRate(void)
{
    return CurrencyDescriptors[EnumValue(CurrencyType::custom)].rate;
}

extern "C" void OpenRCT2ChromeCustomCurrencySetRate(int32_t rate)
{
    rate = std::clamp(rate, 1, 9999);
    CurrencyDescriptors[EnumValue(CurrencyType::custom)].rate = static_cast<int16_t>(rate);
    Config::Get().general.customCurrencyRate = CurrencyDescriptors[EnumValue(CurrencyType::custom)].rate;
    Config::Save();
    GetWindowManager()->InvalidateAll();
}

extern "C" void OpenRCT2ChromeCustomCurrencyGetSymbol(char* out, size_t outLen)
{
    CopyOut(CurrencyDescriptors[EnumValue(CurrencyType::custom)].symbol_unicode, out, outLen);
}

extern "C" void OpenRCT2ChromeCustomCurrencySetSymbol(const char* symbol)
{
    if (symbol == nullptr)
        return;
    auto& desc = CurrencyDescriptors[EnumValue(CurrencyType::custom)];
    std::snprintf(desc.symbol_unicode, sizeof(desc.symbol_unicode), "%s", symbol);
    Config::Get().general.customCurrencySymbol = symbol;
    Config::Save();
    GetWindowManager()->InvalidateAll();
}

extern "C" int32_t OpenRCT2ChromeCustomCurrencyGetAffix(void)
{
    return CurrencyDescriptors[EnumValue(CurrencyType::custom)].affix_unicode == CurrencyAffix::prefix ? 0 : 1;
}

extern "C" void OpenRCT2ChromeCustomCurrencySetAffix(int32_t affix)
{
    const auto value = affix == 0 ? CurrencyAffix::prefix : CurrencyAffix::suffix;
    CurrencyDescriptors[EnumValue(CurrencyType::custom)].affix_unicode = value;
    Config::Get().general.customCurrencyAffix = value;
    Config::Save();
    GetWindowManager()->InvalidateAll();
}

// Changelog / contributors / new version

extern "C" bool OpenRCT2ChromeChangelogGetText(int32_t personality, char* out, size_t outLen)
{
    if (out == nullptr || outLen == 0)
        return false;
    out[0] = '\0';

    auto& env = GetContext()->GetPlatformEnvironment();
    std::string text;
    switch (personality)
    {
        case 1:
            text = File::ReadAllText(env.GetFilePath(PathId::contributors));
            break;
        case 2:
        {
            if (!GetContext()->HasNewVersionInfo())
                return false;
            const auto* info = GetContext()->GetNewVersionInfo();
            text = info != nullptr ? info->changelog : "";
            break;
        }
        default:
            text = File::ReadAllText(env.GetFilePath(PathId::changelog));
            break;
    }
    CopyOut(text, out, outLen);
    return true;
}

// View clipping

extern "C" bool OpenRCT2ChromeViewClippingGetEnabled(void)
{
    auto* w = WindowGetMain();
    return w != nullptr && w->viewport != nullptr && (w->viewport->flags.holder & kVpClipView);
}

extern "C" void OpenRCT2ChromeViewClippingSetEnabled(bool enabled)
{
    auto* w = WindowGetMain();
    if (w == nullptr || w->viewport == nullptr)
        return;
    if (enabled)
        w->viewport->flags.holder |= kVpClipView;
    else
        w->viewport->flags.holder &= ~kVpClipView;
    w->invalidate();
}

extern "C" bool OpenRCT2ChromeViewClippingGetSeeThrough(void)
{
    auto* w = WindowGetMain();
    return w != nullptr && w->viewport != nullptr && (w->viewport->flags.holder & kVpClipViewSeeThrough);
}

extern "C" void OpenRCT2ChromeViewClippingSetSeeThrough(bool enabled)
{
    auto* w = WindowGetMain();
    if (w == nullptr || w->viewport == nullptr)
        return;
    if (enabled)
        w->viewport->flags.holder |= kVpClipViewSeeThrough;
    else
        w->viewport->flags.holder &= ~kVpClipViewSeeThrough;
    w->invalidate();
}

extern "C" int32_t OpenRCT2ChromeViewClippingGetHeight(void)
{
    return gClipHeight;
}

extern "C" void OpenRCT2ChromeViewClippingSetHeight(int32_t height)
{
    gClipHeight = static_cast<uint8_t>(std::clamp(height, 0, 255));
    if (auto* w = WindowGetMain(); w != nullptr)
        w->invalidate();
}

extern "C" void OpenRCT2ChromeViewClippingClearSelection(void)
{
    gClipSelectionA = { 0, 0 };
    gClipSelectionB = { kMaximumMapSizeBig - 1, kMaximumMapSizeBig - 1 };
    OpenRCT2::Drawing::GfxInvalidateScreen();
}

// Asset packs

extern "C" int32_t OpenRCT2ChromeAssetPackCount(void)
{
    auto* mgr = GetContext()->GetAssetPackManager();
    return mgr != nullptr ? static_cast<int32_t>(mgr->GetCount()) : 0;
}

extern "C" void OpenRCT2ChromeAssetPackGetName(int32_t index, char* out, size_t outLen)
{
    CopyOut({}, out, outLen);
    auto* mgr = GetContext()->GetAssetPackManager();
    if (mgr == nullptr || index < 0)
        return;
    if (auto* pack = mgr->GetAssetPack(static_cast<size_t>(index)); pack != nullptr)
        CopyOut(pack->Name, out, outLen);
}

extern "C" bool OpenRCT2ChromeAssetPackGetEnabled(int32_t index)
{
    auto* mgr = GetContext()->GetAssetPackManager();
    if (mgr == nullptr || index < 0)
        return false;
    auto* pack = mgr->GetAssetPack(static_cast<size_t>(index));
    return pack != nullptr && pack->IsEnabled();
}

extern "C" void OpenRCT2ChromeAssetPackSetEnabled(int32_t index, bool enabled)
{
    auto* mgr = GetContext()->GetAssetPackManager();
    if (mgr == nullptr || index < 0)
        return;
    if (auto* pack = mgr->GetAssetPack(static_cast<size_t>(index)); pack != nullptr)
        pack->SetEnabled(enabled);
}

extern "C" void OpenRCT2ChromeAssetPackMove(int32_t index, int32_t direction)
{
    auto* mgr = GetContext()->GetAssetPackManager();
    if (mgr == nullptr || index < 0)
        return;
    const auto count = static_cast<int32_t>(mgr->GetCount());
    if (direction < 0 && index > 0)
        mgr->Swap(static_cast<size_t>(index), static_cast<size_t>(index - 1));
    else if (direction > 0 && index < count - 1)
        mgr->Swap(static_cast<size_t>(index), static_cast<size_t>(index + 1));
}

extern "C" void OpenRCT2ChromeAssetPackApply(void)
{
    auto& objectManager = GetContext()->GetObjectManager();
    objectManager.ResetObjects();
    if (auto* mgr = GetContext()->GetAssetPackManager(); mgr != nullptr)
        mgr->SaveEnabledAssetPacks();
}

// Options config bools

extern "C" bool OpenRCT2ChromeConfigGetBool(int32_t key)
{
    if (auto* p = ConfigBoolPtr(key); p != nullptr)
        return *p;
    return false;
}

extern "C" void OpenRCT2ChromeConfigSetBool(int32_t key, bool value)
{
    if (auto* p = ConfigBoolPtr(key); p != nullptr)
        *p = value;
}

extern "C" void OpenRCT2ChromeConfigSave(void)
{
    Config::Save();
}

// Cheats

extern "C" bool OpenRCT2ChromeCheatGet(int32_t type)
{
    return CheatStateGet(static_cast<CheatType>(type));
}

extern "C" void OpenRCT2ChromeCheatToggle(int32_t type)
{
    const auto cheat = static_cast<CheatType>(type);
    if (cheat == CheatType::noMoney)
    {
        CheatsSet(CheatType::noMoney, getGameState().park.flags.has(ParkFlag::noMoney) ? 0 : 1);
        return;
    }
    CheatsSet(cheat);
}

extern "C" void OpenRCT2ChromeCheatRun(int32_t type, int64_t p1, int64_t p2)
{
    CheatsSet(static_cast<CheatType>(type), p1, p2);
}

// Shortcut keys list

extern "C" int32_t OpenRCT2ChromeShortcutCount(void)
{
    if (gShortcutIds.empty())
        ShortcutRebuildIndex();
    return static_cast<int32_t>(gShortcutIds.size());
}

extern "C" void OpenRCT2ChromeShortcutGetId(int32_t index, char* out, size_t outLen)
{
    CopyOut(
        index >= 0 && static_cast<size_t>(index) < gShortcutIds.size() ? gShortcutIds[static_cast<size_t>(index)]
                                                                         : std::string(),
        out, outLen);
}

extern "C" void OpenRCT2ChromeShortcutGetName(int32_t index, char* out, size_t outLen)
{
    CopyOut({}, out, outLen);
    const auto* sc = ShortcutAt(index);
    if (sc == nullptr)
        return;
    if (sc->localisedName != kStringIdNone)
    {
        if (const char* s = LanguageGetString(sc->localisedName); s != nullptr)
        {
            CopyOut(s, out, outLen);
            return;
        }
    }
    CopyOut(sc->customName, out, outLen);
}

extern "C" void OpenRCT2ChromeShortcutGetChord(int32_t index, char* out, size_t outLen)
{
    CopyOut({}, out, outLen);
    const auto* sc = ShortcutAt(index);
    if (sc == nullptr || sc->current.empty())
        return;
    CopyOut(sc->current[0].toString(), out, outLen);
}

extern "C" void OpenRCT2ChromeShortcutRemove(const char* id)
{
    if (id == nullptr)
        return;
    auto* sc = GetShortcutManager().getShortcut(id);
    if (sc == nullptr)
        return;
    sc->current.clear();
    GetShortcutManager().saveUserBindings();
}

extern "C" void OpenRCT2ChromeShortcutResetAll(void)
{
    auto& mgr = GetShortcutManager();
    for (auto& pair : mgr.shortcuts)
    {
        pair.second.current = pair.second.standard;
    }
    mgr.saveUserBindings();
    ShortcutRebuildIndex();
}

extern "C" void OpenRCT2ChromeShortcutApplyChord(const char* id, const char* chord)
{
    if (id == nullptr)
        return;
    auto* sc = GetShortcutManager().getShortcut(id);
    if (sc == nullptr)
        return;
    if (chord == nullptr || chord[0] == '\0')
        sc->current.clear();
    else
        sc->current = { ShortcutInput(chord) };
    GetShortcutManager().saveUserBindings();
}

// Themes

extern "C" int32_t OpenRCT2ChromeThemeCount(void)
{
    return static_cast<int32_t>(ThemeManagerGetNumAvailableThemes());
}

extern "C" void OpenRCT2ChromeThemeGetName(int32_t index, char* out, size_t outLen)
{
    CopyOut({}, out, outLen);
    if (index < 0 || static_cast<size_t>(index) >= ThemeManagerGetNumAvailableThemes())
        return;
    if (const utf8* name = ThemeManagerGetAvailableThemeName(static_cast<size_t>(index)); name != nullptr)
        CopyOut(name, out, outLen);
}

extern "C" int32_t OpenRCT2ChromeThemeGetActive(void)
{
    return static_cast<int32_t>(ThemeManagerGetAvailableThemeIndex());
}

extern "C" void OpenRCT2ChromeThemeSetActive(int32_t index)
{
    if (index < 0 || static_cast<size_t>(index) >= ThemeManagerGetNumAvailableThemes())
        return;
    ThemeManagerSetActiveAvailableTheme(static_cast<size_t>(index));
}

extern "C" uint8_t OpenRCT2ChromeThemeGetFlags(void)
{
    return ThemeGetFlags();
}

extern "C" void OpenRCT2ChromeThemeToggleFlag(uint8_t flag)
{
    ThemeSetFlags(ThemeGetFlags() ^ flag);
    ThemeSave();
    ColourSchemeUpdateAll();
}

// New campaign

extern "C" int32_t OpenRCT2ChromeCampaignRideCount(int16_t campaignType)
{
    if (gCampaignType != campaignType)
        CampaignRebuildTargets(campaignType);
    if (campaignType == ADVERTISING_CAMPAIGN_FOOD_OR_DRINK_FREE)
        return static_cast<int32_t>(gCampaignShops.size());
    // Park-wide campaigns need no target.
    if (CampaignIsParkWide(campaignType))
        return 0;
    return static_cast<int32_t>(gCampaignRides.size());
}

extern "C" void OpenRCT2ChromeCampaignRideName(int16_t campaignType, int32_t index, char* out, size_t outLen)
{
    CopyOut({}, out, outLen);
    if (gCampaignType != campaignType)
        CampaignRebuildTargets(campaignType);
    if (campaignType == ADVERTISING_CAMPAIGN_FOOD_OR_DRINK_FREE)
    {
        if (index < 0 || static_cast<size_t>(index) >= gCampaignShops.size())
            return;
        const auto& naming = GetShopItemDescriptor(gCampaignShops[static_cast<size_t>(index)]).Naming;
        if (const char* s = LanguageGetString(naming.Plural); s != nullptr)
            CopyOut(s, out, outLen);
        return;
    }
    if (index < 0 || static_cast<size_t>(index) >= gCampaignRides.size())
        return;
    if (auto* ride = GetRide(gCampaignRides[static_cast<size_t>(index)]); ride != nullptr)
        CopyOut(ride->getName(), out, outLen);
}

extern "C" void OpenRCT2ChromeCampaignStart(int16_t campaignType, int32_t rideIndex, int32_t weeks)
{
    weeks = std::clamp(weeks, 2, 12);
    if (gCampaignType != campaignType)
        CampaignRebuildTargets(campaignType);

    uint16_t rideOrItem = 0;
    if (campaignType == ADVERTISING_CAMPAIGN_FOOD_OR_DRINK_FREE)
    {
        if (rideIndex < 0 || static_cast<size_t>(rideIndex) >= gCampaignShops.size())
            return;
        rideOrItem = static_cast<uint16_t>(EnumValue(gCampaignShops[static_cast<size_t>(rideIndex)]));
    }
    else if (!CampaignIsParkWide(campaignType))
    {
        if (rideIndex < 0 || static_cast<size_t>(rideIndex) >= gCampaignRides.size())
            return;
        rideOrItem = gCampaignRides[static_cast<size_t>(rideIndex)].ToUnderlying();
    }

    auto gameAction = GameActions::ParkMarketingAction(campaignType, rideOrItem, weeks);
    GameActions::Execute(&gameAction, getGameState());
}

// Recent news

extern "C" void OpenRCT2ChromeNewsRefresh(void)
{
    NewsRebuild();
}

extern "C" int32_t OpenRCT2ChromeNewsCount(void)
{
    return static_cast<int32_t>(gNewsRows.size());
}

extern "C" void OpenRCT2ChromeNewsGetDate(int32_t index, char* out, size_t outLen)
{
    const auto* row = NewsAt(index);
    CopyOut(row != nullptr ? row->date : std::string(), out, outLen);
}

extern "C" void OpenRCT2ChromeNewsGetText(int32_t index, char* out, size_t outLen)
{
    const auto* row = NewsAt(index);
    CopyOut(row != nullptr ? row->text : std::string(), out, outLen);
}

extern "C" bool OpenRCT2ChromeNewsHasSubject(int32_t index)
{
    const auto* row = NewsAt(index);
    return row != nullptr && row->hasSubject;
}

extern "C" bool OpenRCT2ChromeNewsHasLocation(int32_t index)
{
    const auto* row = NewsAt(index);
    return row != nullptr && row->hasLocation;
}

extern "C" void OpenRCT2ChromeNewsOpenSubject(int32_t index)
{
    const auto* row = NewsAt(index);
    if (row == nullptr || !row->hasSubject)
        return;
    News::OpenSubject(row->type, static_cast<int32_t>(row->assoc));
}

extern "C" void OpenRCT2ChromeNewsLocate(int32_t index)
{
    const auto* row = NewsAt(index);
    if (row == nullptr || !row->hasLocation)
        return;
    auto subjectLoc = News::GetSubjectLocation(row->type, static_cast<int32_t>(row->assoc));
    if (!subjectLoc.has_value())
        return;
    if (auto* mainWindow = WindowGetMain(); mainWindow != nullptr)
        WindowScrollToLocation(*mainWindow, subjectLoc.value());
}
