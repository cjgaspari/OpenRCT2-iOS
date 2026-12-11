/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#pragma once

#include <cstddef>
#include <cstdint>
#include <functional>
#include <string>
#include <string_view>

namespace OpenRCT2
{
    enum class WindowClass : uint8_t;
}

namespace OpenRCT2::Ui::Chrome
{
    /**
     * Native panels shared by the Mac and iPhone/iPad chrome. One SwiftUI view
     * per kind lives in ChromeKit; the platform presenter decides how to show it
     * (Mac: NSPanel with Liquid Glass, iOS: medium/large sheet or overlay).
     *
     * Values cross the Swift @_cdecl bridge as Int32 and mirror the Swift
     * `ChromePanelKind` enum: never renumber, only append.
     */
    enum class ChromePanelKind : int32_t
    {
        options = 1,
        cheats = 2,
        themes = 3,
        newCampaign = 4, // arg: campaign type
        recentNews = 5,
        about = 6,
        objectLoadError = 7, // text: path, detail: "name\ttype" rows
        shortcutKeys = 8,
        customCurrency = 9,
        debugPaint = 10,
        transparency = 11,
        viewClipping = 12,
        assetPacks = 13,
        changelog = 14, // arg: 0 changelog, 1 contributors, 2 new version
        progress = 15, // text: caption
        networkStatus = 16, // text: caption
        glassStyleLab = 17, // Swift-initiated developer labs
        uiLab = 18,
    };

    /**
     * UI Lab gate: false when the user switched this native surface back to
     * the classic engine window (persisted; Mac and iPhone/iPad).
     */
    bool NativeSurfaceEnabled(const char* surfaceId);

    /**
     * Shows a native panel. `surfaceId` is the UI Lab surface that may
     * switch it back to the classic engine window.
     * Returns false when the caller should open the engine window instead.
     */
    bool PresentPanel(
        ChromePanelKind kind, const char* surfaceId, int32_t arg = 0, std::string_view text = {},
        std::string_view detail = {});

    // Classic window classes with a native panel that needs no arguments.
    bool PresentPanelForWindowClass(WindowClass cls);

    // Progress / network status (non-blocking). Main thread only; from a worker
    // thread they return false so the engine keeps its classic window.
    bool ProgressOpen(std::string_view text);
    void ProgressSet(uint32_t current, uint32_t total);
    void ProgressClose();
    bool NetworkStatusOpen(std::string_view text);
    void NetworkStatusClose();

    /**
     * Asynchronous prompts. The platform shows a native alert and answers
     * through OpenRCT2ChromePromptResolve: the Mac answers at once (NSAlert
     * runModal), iOS later from SwiftUI. Answers run on the game loop from
     * DrainPanelPrompts(), never from inside a SwiftUI callback.
     *
     * `onChoice` receives the button index (0..2), or -1 when dismissed.
     * `pauseForModal` pauses single-player games while the prompt is up, as
     * the classic save/fire/demolish prompt windows do.
     */
    bool PromptConfirm(
        std::string_view title, std::string_view message, std::string_view button0, std::string_view button1,
        std::string_view button2, bool pauseForModal, std::function<void(int32_t choice)> onChoice);

    // Text field prompt: `onDone(true, text)` on OK, `onDone(false, {})` on Cancel.
    bool PromptText(
        std::string_view title, std::string_view message, std::string_view initial, size_t maxLength,
        std::function<void(bool ok, std::string text)> onDone);

    // Runs answered prompts. Called from the platform chrome tick (game loop).
    void DrainPanelPrompts();

    // Engine prompt flows routed to PromptConfirm. Return false to fall back
    // to the classic engine window.
    bool PromptSaveBeforeLoadOrQuit();
    bool PromptFireStaff(uint16_t peepId);
    bool PromptDemolishRide(uint16_t rideId, bool refurbish);
} // namespace OpenRCT2::Ui::Chrome

// Answer from the platform alert (Swift). Safe to call from the main thread at
// any time; the work runs at the next DrainPanelPrompts().
extern "C" void OpenRCT2ChromePromptResolve(int32_t promptId, int32_t choice, const char* text);

// Data bridges for the ChromeKit panel views (Swift @_silgen_name).
extern "C" {
void OpenRCT2ChromeVersionString(char* out, size_t outLen);
bool OpenRCT2ChromeDebugPaintGet(int32_t flag);
void OpenRCT2ChromeDebugPaintSet(int32_t flag, bool value);
uint32_t OpenRCT2ChromeTransparencyGet(void);
void OpenRCT2ChromeTransparencyToggle(uint32_t flag);
int32_t OpenRCT2ChromeCustomCurrencyGetRate(void);
void OpenRCT2ChromeCustomCurrencySetRate(int32_t rate);
void OpenRCT2ChromeCustomCurrencyGetSymbol(char* out, size_t outLen);
void OpenRCT2ChromeCustomCurrencySetSymbol(const char* symbol);
int32_t OpenRCT2ChromeCustomCurrencyGetAffix(void);
void OpenRCT2ChromeCustomCurrencySetAffix(int32_t affix);
bool OpenRCT2ChromeChangelogGetText(int32_t personality, char* out, size_t outLen);
bool OpenRCT2ChromeViewClippingGetEnabled(void);
void OpenRCT2ChromeViewClippingSetEnabled(bool enabled);
bool OpenRCT2ChromeViewClippingGetSeeThrough(void);
void OpenRCT2ChromeViewClippingSetSeeThrough(bool enabled);
int32_t OpenRCT2ChromeViewClippingGetHeight(void);
void OpenRCT2ChromeViewClippingSetHeight(int32_t height);
void OpenRCT2ChromeViewClippingClearSelection(void);
int32_t OpenRCT2ChromeAssetPackCount(void);
void OpenRCT2ChromeAssetPackGetName(int32_t index, char* out, size_t outLen);
bool OpenRCT2ChromeAssetPackGetEnabled(int32_t index);
void OpenRCT2ChromeAssetPackSetEnabled(int32_t index, bool enabled);
void OpenRCT2ChromeAssetPackMove(int32_t index, int32_t direction);
void OpenRCT2ChromeAssetPackApply(void);
bool OpenRCT2ChromeConfigGetBool(int32_t key);
void OpenRCT2ChromeConfigSetBool(int32_t key, bool value);
void OpenRCT2ChromeConfigSave(void);
bool OpenRCT2ChromeOptionVisible(int32_t key);
bool OpenRCT2ChromeOptionEnabled(int32_t key);
int32_t OpenRCT2ChromeOptionGet(int32_t key);
void OpenRCT2ChromeOptionSet(int32_t key, int32_t value);
int32_t OpenRCT2ChromeOptionChoiceCount(int32_t key);
void OpenRCT2ChromeOptionChoiceName(int32_t key, int32_t index, char* out, size_t outLen);
void OpenRCT2ChromeOptionGetText(int32_t key, char* out, size_t outLen);
void OpenRCT2ChromeOpenRelatedWindow(int32_t which);
bool OpenRCT2ChromeCheatGet(int32_t type);
void OpenRCT2ChromeCheatToggle(int32_t type);
void OpenRCT2ChromeCheatRun(int32_t type, int64_t p1, int64_t p2);
int32_t OpenRCT2ChromeShortcutCount(void);
void OpenRCT2ChromeShortcutGetId(int32_t index, char* out, size_t outLen);
void OpenRCT2ChromeShortcutGetName(int32_t index, char* out, size_t outLen);
void OpenRCT2ChromeShortcutGetChord(int32_t index, char* out, size_t outLen);
void OpenRCT2ChromeShortcutRemove(const char* id);
void OpenRCT2ChromeShortcutResetAll(void);
void OpenRCT2ChromeShortcutApplyChord(const char* id, const char* chord);
int32_t OpenRCT2ChromeThemeCount(void);
void OpenRCT2ChromeThemeGetName(int32_t index, char* out, size_t outLen);
int32_t OpenRCT2ChromeThemeGetActive(void);
void OpenRCT2ChromeThemeSetActive(int32_t index);
uint8_t OpenRCT2ChromeThemeGetFlags(void);
void OpenRCT2ChromeThemeToggleFlag(uint8_t flag);
int32_t OpenRCT2ChromeCampaignRideCount(int16_t campaignType);
void OpenRCT2ChromeCampaignRideName(int16_t campaignType, int32_t index, char* out, size_t outLen);
void OpenRCT2ChromeCampaignStart(int16_t campaignType, int32_t rideIndex, int32_t weeks);
void OpenRCT2ChromeNewsRefresh(void);
int32_t OpenRCT2ChromeNewsCount(void);
void OpenRCT2ChromeNewsGetDate(int32_t index, char* out, size_t outLen);
void OpenRCT2ChromeNewsGetText(int32_t index, char* out, size_t outLen);
bool OpenRCT2ChromeNewsHasSubject(int32_t index);
bool OpenRCT2ChromeNewsHasLocation(int32_t index);
void OpenRCT2ChromeNewsOpenSubject(int32_t index);
void OpenRCT2ChromeNewsLocate(int32_t index);
}
