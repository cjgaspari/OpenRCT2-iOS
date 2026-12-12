/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Native Mac UI ports (Tier 1–2). TARGET_OS_OSX only — not Catalyst.
 *****************************************************************************/

#pragma once

#include <cstddef>
#include <cstdint>

#if defined(__APPLE__) && defined(__MACH__)
    #include <TargetConditionals.h>
#endif

#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_OSX

#ifdef __cplusplus
extern "C" {
#endif

/*
 * The native panels (Options, Cheats, Themes, news, prompts, progress, ...)
 * are shared with iPhone/iPad: see shared/chrome-core/ChromePanels.h.
 */

/** NSAlert confirm, used by the Mac save browser. Returns 0/1/2 for buttons; -1 cancelled. */
int32_t OpenRCT2MacNativeAlertConfirm(
    const char* title, const char* message, const char* button0, const char* button1, const char* button2);

/** Title / Tier-3 browsers — Liquid Glass chrome, dense lists. */
bool OpenRCT2MacNativeScenarioSelectPresent(void);
bool OpenRCT2MacNativeLoadParkPresent(void);
bool OpenRCT2MacNativeSaveParkPresent(void);

int32_t OpenRCT2MacNativeScenarioTabCount(void);
bool OpenRCT2MacNativeScenarioTabVisible(int32_t tab);
void OpenRCT2MacNativeScenarioTabName(int32_t tab, char* out, size_t outLen);
int32_t OpenRCT2MacNativeScenarioGetActiveTab(void);
void OpenRCT2MacNativeScenarioSetActiveTab(int32_t tab);
int32_t OpenRCT2MacNativeScenarioRowCount(void);
int32_t OpenRCT2MacNativeScenarioRowKind(int32_t row);
void OpenRCT2MacNativeScenarioRowName(int32_t row, char* out, size_t outLen);
void OpenRCT2MacNativeScenarioRowDetails(int32_t row, char* out, size_t outLen);
bool OpenRCT2MacNativeScenarioRowLocked(int32_t row);
bool OpenRCT2MacNativeScenarioSelectRow(int32_t row);
void OpenRCT2MacNativeScenarioRequestPreview(int32_t row);

void OpenRCT2MacNativeSaveFileRefresh(void);
int32_t OpenRCT2MacNativeSaveFileCount(void);
void OpenRCT2MacNativeSaveFileGetName(int32_t index, char* out, size_t outLen);
void OpenRCT2MacNativeSaveFileGetDate(int32_t index, char* out, size_t outLen);
bool OpenRCT2MacNativeSaveFileLoad(int32_t index);
void OpenRCT2MacNativeSaveFileGetDefaultName(char* out, size_t outLen);
bool OpenRCT2MacNativeSaveFileSave(const char* name);
bool OpenRCT2MacNativeSaveFileSaveIndex(int32_t index);

/** Live Glass Style Lab — knobs for clear/regular, dimming, frost, tint. */
bool OpenRCT2MacNativeGlassStyleLabPresent(void);

/** UI Lab — native vs classic per surface (persisted). */
bool OpenRCT2MacNativeUILabPresent(void);
/** @return false → Present should fall back to classic engine UI. */
bool OpenRCT2MacUINativeEnabled(const char* surfaceId);
/** Called when a UI Lab surface toggle changes (recreate title/chrome as needed). */
void OpenRCT2MacUINotifySurfaceChanged(const char* surfaceId);
/** Classic engine toolbars when park glass HUD is disabled in UI Lab. */
bool OpenRCT2MacShouldCreateDesktopChromeWindows(void);
int32_t OpenRCT2MacLiquidGlassChromeTopInset(void);

#ifdef __cplusplus
}

#include <functional>
#include <string_view>

#include <openrct2/interface/WindowTypes.h>

namespace OpenRCT2::Ui
{
    /** Store scenario-select callback then present Mac glass picker. */
    bool MacNativeScenarioSelectOpen(std::function<void(std::string_view)> callback);
    /** Present Mac glass load-park browser (registers FileBrowser callback). */
    bool MacNativeLoadParkOpen(std::function<void(ModalResult, std::string_view)> callback, bool isJsCallback);
    /** Present Mac glass save-park browser (Save / Save As; registers FileBrowser callback). */
    bool MacNativeSaveParkOpen(
        std::string_view defaultPath, std::function<void(ModalResult, std::string_view)> callback, bool isJsCallback);
} // namespace OpenRCT2::Ui
#endif

#endif // TARGET_OS_OSX
