/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#pragma once

#include <cstddef>
#include <cstdint>
#include <functional>
#include <openrct2/core/StringTypes.h>
#include <openrct2/interface/WindowTypes.h>
#include <openrct2/localisation/StringIdType.h>
#include <string>
#include <string_view>

struct TrackDesign;
struct TrackDesignFileRef;

namespace OpenRCT2
{
    class Formatter;
    enum class ObjectType : uint8_t;
    struct ObjectEntryDescriptor;
    struct Peep;
    struct Ride;
} // namespace OpenRCT2

namespace OpenRCT2::Ui
{
    /**
     * Fork-owned hooks that let a platform replace an engine window with a
     * native one (Mac Liquid Glass panels, alerts and toasts).
     *
     * Each hook returns true when the native UI handled the request, in which
     * case the caller skips the engine window. On platforms without native
     * replacements every hook returns false, so call sites need no
     * `#if TARGET_OS_*` blocks and upstream window files stay a one-line diff.
     */

    // Window-manager Create hook, keyed by class: panels whose native
    // replacement needs no arguments.
    bool OpenNativeWindow(WindowClass cls);

    bool NativeErrorToast(std::string_view formattedMessage);
    bool NativeTextInput(
        WindowBase* callWindow, WidgetIndex callWidget, StringId title, StringId description, const Formatter& descriptionArgs,
        const utf8* existingText, int32_t maxLength);
    bool NativeTextInput(
        std::string_view title, std::string_view description, std::string_view initialValue, size_t maxLength,
        const std::function<void(std::string_view)>& callback, const std::function<void()>& cancelCallback);
    bool NativeTrackDeletePrompt(TrackDesignFileRef* tdFileRef);
    bool NativeObjectLoadError(
        const utf8* path, size_t numMissingObjects, const ObjectEntryDescriptor* missingObjects,
        StringId (*objectTypeName)(ObjectType));
    bool NativeChangelog(WindowView personality);
    bool NativeOverwritePrompt(
        std::string_view name, std::string_view path, LoadSaveAction action, LoadSaveType type, TrackDesign* trackDesign);
    bool NativeProgressOpen(const std::string& text, CloseCallback onClose);
    void NativeProgressSet(uint32_t currentProgress, uint32_t totalCount);
    void NativeProgressClose();
    bool NativeNetworkStatusOpen(const std::string& text);
    void NativeNetworkStatusClose();
    bool NativeResetShortcutsPrompt(const std::function<void()>& resetActiveTab);
    bool NativeFireStaffPrompt(const Peep* peep);
    bool NativeRideDemolishPrompt(const Ride& ride, bool refurbish);
    bool NativeNewCampaign(int16_t campaignType);
} // namespace OpenRCT2::Ui
