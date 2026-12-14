/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#pragma once

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Action codes: OpenRCT2::Ui::Chrome::ChromeAction (shared/chrome-core/ChromeAction.h).


void* OpenRCT2TouchChromeAttach(void* parentView, void (*onAction)(int32_t, int32_t));
void OpenRCT2TouchChromeDetach(void* session);
void OpenRCT2TouchChromeSetParkOpen(void* session, bool open);
void OpenRCT2TouchChromeSetTitleStartupOpen(void* session, bool open);
void OpenRCT2TouchChromeSetState(void* session, bool paused, uint8_t speed, uint32_t flags);
void OpenRCT2TouchChromeSetStatus(
    void* session, const char* cash, const char* guests, const char* rating, const char* date,
    const char* temperature, const char* weather);
void OpenRCT2TouchChromePresentScenarioPicker(void* session, const char* snapshotJSON);
void OpenRCT2TouchChromeDismissScenarioPicker(void* session);
void OpenRCT2TouchChromeSetScenarioPreviewLoading(void* session, int32_t scenarioID, bool loading);
void OpenRCT2TouchChromeSetScenarioPreview(
    void* session, int32_t scenarioID, const uint8_t* rgba, int32_t width, int32_t height);
void OpenRCT2TouchChromePresentLoadSave(void* session, const char* snapshotJSON);
void OpenRCT2TouchChromeDismissLoadSave(void* session);
bool OpenRCT2TouchChromeCopyPendingSaveName(void* session, char* buffer, int32_t length);
void OpenRCT2TouchChromeBringToFront(void* session);
void OpenRCT2TouchChromeHandleAction(int32_t code, int32_t extra);

#ifdef __cplusplus
}
#endif
