/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#include "NativeWindowHooks.h"

#if defined(__APPLE__) && defined(__MACH__)
    #include <TargetConditionals.h>
#endif

#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_OSX
    #define OPENRCT2_MAC_GLASS 1
#else
    #define OPENRCT2_MAC_GLASS 0
#endif

// Mac Liquid Glass and iPhone/iPad share the ChromeKit native panels.
#if defined(__APPLE__) && defined(__MACH__) && (TARGET_OS_OSX || TARGET_OS_IOS)
    #define OPENRCT2_NATIVE_PANELS 1
#else
    #define OPENRCT2_NATIVE_PANELS 0
#endif

#if OPENRCT2_NATIVE_PANELS
    #include "../windows/Windows.h"
    #include "FileBrowser.h"
    #include "chrome-core/ChromePanels.h"

    #include <algorithm>
    #include <cstdio>
    #include <openrct2/Context.h>
    #include <openrct2/audio/Audio.h>
    #include <openrct2/entity/Peep.h>
    #include <openrct2/interface/WindowBase.h>
    #include <openrct2/interface/WindowClasses.h>
    #include <openrct2/localisation/Formatter.h>
    #include <openrct2/localisation/Formatting.h>
    #include <openrct2/localisation/Language.h>
    #include <openrct2/localisation/StringIds.h>
    #include <openrct2-ui/UiStringIds.h>
    #include <openrct2/object/Object.h>
    #include <openrct2/ride/Ride.h>
    #include <openrct2/ride/TrackDesignRepository.h>
    #include <openrct2/ui/WindowManager.h>
    #include <sstream>
    #include <vector>
#endif

#if OPENRCT2_MAC_GLASS
    #include "MacNativeUI.h"

extern "C" void OpenRCT2MacNativeErrorToast(const char* message);
#endif

#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_IOS
    #define OPENRCT2_TOUCH_IOS 1
#else
    #define OPENRCT2_TOUCH_IOS 0
#endif

namespace OpenRCT2::Ui
{
#if OPENRCT2_NATIVE_PANELS
    bool OpenNativeWindow(WindowClass cls)
    {
        switch (cls)
        {
    #if OPENRCT2_MAC_GLASS
            // UI Lab titleStartup: native Mac title chrome replaces these.
            case WindowClass::titleMenu:
            case WindowClass::titleVersion:
            case WindowClass::titleOptions:
            case WindowClass::titleLogo:
            case WindowClass::titleExit:
                return OpenRCT2MacUINativeEnabled("titleStartup");
    #endif
    #if OPENRCT2_TOUCH_IOS
            // UI Lab titleStartup: iOS SwiftUI title startup replaces classic title windows.
            case WindowClass::titleMenu:
            case WindowClass::titleVersion:
            case WindowClass::titleOptions:
            case WindowClass::titleLogo:
            case WindowClass::titleExit:
                return Chrome::NativeSurfaceEnabled("titleStartup");
    #endif
            default:
                return Chrome::PresentPanelForWindowClass(cls);
        }
    }

    bool NativeErrorToast([[maybe_unused]] std::string_view buffer)
    {
    #if OPENRCT2_MAC_GLASS
        // CJ HIG 3A: errors share the bottom-centre Liquid Glass toast with news.
        std::string plain;
        plain.reserve(buffer.size());
        for (size_t i = 0; i < buffer.size();)
        {
            if (buffer[i] == '{')
            {
                auto end = buffer.find('}', i);
                if (end != std::string_view::npos)
                {
                    i = end + 1;
                    continue;
                }
            }
            plain.push_back(buffer[i]);
            ++i;
        }
        while (!plain.empty() && (plain.front() == '\n' || plain.front() == ' '))
            plain.erase(plain.begin());
        Audio::Play(Audio::SoundId::error, 100, ContextGetWidth() / 2);
        OpenRCT2MacNativeErrorToast(plain.c_str());
        return true;
    #else
        return false;
    #endif
    }

    bool NativeTextInput(
        WindowBase* callWindow, WidgetIndex callWidget, StringId title, StringId description, const Formatter& descriptionArgs,
        const utf8* existingText, int32_t maxLength)
    {
        const char* titleStr = LanguageGetString(title);
        const auto descStr = FormatStringIDLegacy(description, descriptionArgs.Data());
        // Never hold the window across the async gap (iOS answers later): find
        // it again by class and number when the answer arrives.
        const auto cls = callWindow != nullptr ? callWindow->classification : WindowClass::null;
        const auto number = callWindow != nullptr ? callWindow->number : WindowNumber{};
        return Chrome::PromptText(
            titleStr != nullptr ? titleStr : "", descStr, existingText != nullptr ? existingText : "",
            static_cast<size_t>(std::max(maxLength, 1)), [cls, number, callWidget](bool ok, std::string text) {
                if (!ok || cls == WindowClass::null)
                    return;
                if (auto* w = GetWindowManager()->FindByNumber(cls, number); w != nullptr)
                    w->onTextInput(callWidget, text);
            });
    }

    bool NativeTextInput(
        std::string_view title, std::string_view description, std::string_view initialValue, size_t maxLength,
        const std::function<void(std::string_view)>& callback, const std::function<void()>& cancelCallback)
    {
        return Chrome::PromptText(
            title, description, initialValue, std::max(maxLength, size_t{ 1 }),
            [callback, cancelCallback](bool ok, std::string text) {
                if (ok)
                {
                    if (callback)
                        callback(text);
                }
                else if (cancelCallback)
                {
                    cancelCallback();
                }
            });
    }

    bool NativeTrackDeletePrompt(TrackDesignFileRef* tdFileRef)
    {
        if (tdFileRef == nullptr)
            return false;

        char message[512];
        std::snprintf(
            message, sizeof(message), "Are you sure you want to permanently delete \"%s\"?", tdFileRef->name.c_str());
        // Copy the path: the file ref may be gone when the answer arrives.
        return Chrome::PromptConfirm(
            "Delete File", message, "Delete", "Cancel", {}, false, [tdPath = tdFileRef->path](int32_t choice) {
                if (choice != 0)
                    return;
                if (TrackRepositoryDelete(tdPath))
                {
                    GetWindowManager()->CloseByClass(WindowClass::manageTrackDesign);
                    Windows::WindowTrackDesignListReloadTracks();
                }
                else
                {
                    ContextShowError(STR_CANT_DELETE_TRACK_DESIGN, STR_FILE_IS_WRITE_PROTECTED_OR_LOCKED, {});
                }
            });
    }

    bool NativeObjectLoadError(
        const utf8* path, size_t numMissingObjects, const ObjectEntryDescriptor* missingObjects,
        StringId (*objectTypeName)(ObjectType))
    {
        std::ostringstream rows;
        for (size_t i = 0; i < numMissingObjects; i++)
        {
            const auto& entry = missingObjects[i];
            rows << entry.GetName();
            rows << '\t';
            const auto typeId = objectTypeName(entry.GetType());
            if (const char* typeStr = LanguageGetString(typeId); typeStr != nullptr)
                rows << typeStr;
            rows << '\n';
        }
        return Chrome::PresentPanel(
            Chrome::ChromePanelKind::objectLoadError, "objectLoadError", 0, path != nullptr ? path : "", rows.str());
    }

    bool NativeChangelog(WindowView personality)
    {
        int32_t p = 0;
        switch (personality)
        {
            case WindowView::contributors:
                p = 1;
                break;
            case WindowView::newVersionInfo:
                p = 2;
                break;
            default:
                p = 0;
                break;
        }
        return Chrome::PresentPanel(Chrome::ChromePanelKind::changelog, "changelog", p);
    }

    bool NativeOverwritePrompt(
        std::string_view name, std::string_view path, LoadSaveAction action, LoadSaveType type, TrackDesign* trackDesign)
    {
        char message[512];
        std::snprintf(
            message, sizeof(message), "\"%.*s\" already exists. Overwrite it?", static_cast<int>(name.size()), name.data());
        // The track design belongs to the load/save window, which stays open
        // under the prompt, as it does under the classic overwrite window.
        return Chrome::PromptConfirm(
            "Overwrite File", message, "Overwrite", "Cancel", {}, false,
            [pathCopy = std::string(path), action, type, trackDesign](int32_t choice) {
                if (choice == 0)
                    FileBrowser::Select(pathCopy.c_str(), action, type, trackDesign);
            });
    }

    bool NativeProgressOpen(const std::string& text, [[maybe_unused]] CloseCallback onClose)
    {
        return Chrome::ProgressOpen(text);
    }

    void NativeProgressSet(uint32_t currentProgress, uint32_t totalCount)
    {
        Chrome::ProgressSet(currentProgress, totalCount);
    }

    void NativeProgressClose()
    {
        Chrome::ProgressClose();
    }

    bool NativeNetworkStatusOpen(const std::string& text)
    {
        return Chrome::NetworkStatusOpen(text);
    }

    void NativeNetworkStatusClose()
    {
        Chrome::NetworkStatusClose();
    }

    bool NativeResetShortcutsPrompt(const std::function<void()>& resetActiveTab)
    {
        return Chrome::PromptConfirm(
            "Reset Shortcuts", "Reset all shortcuts on the active tab to defaults?", "Reset", "Cancel", {}, false,
            [resetActiveTab](int32_t choice) {
                if (choice == 0 && resetActiveTab)
                    resetActiveTab();
            });
    }

    bool NativeFireStaffPrompt(const Peep* peep)
    {
        return peep != nullptr && Chrome::PromptFireStaff(static_cast<uint16_t>(peep->id.ToUnderlying()));
    }

    bool NativeRideDemolishPrompt(const Ride& ride, bool refurbish)
    {
        return Chrome::PromptDemolishRide(static_cast<uint16_t>(ride.id.ToUnderlying()), refurbish);
    }

    bool NativeNewCampaign(int16_t campaignType)
    {
        return Chrome::PresentPanel(Chrome::ChromePanelKind::newCampaign, "newCampaign", campaignType);
    }
#else
    bool OpenNativeWindow(WindowClass)
    {
        return false;
    }
    bool NativeErrorToast(std::string_view)
    {
        return false;
    }
    bool NativeTextInput(WindowBase*, WidgetIndex, StringId, StringId, const Formatter&, const utf8*, int32_t)
    {
        return false;
    }
    bool NativeTextInput(
        std::string_view, std::string_view, std::string_view, size_t, const std::function<void(std::string_view)>&,
        const std::function<void()>&)
    {
        return false;
    }
    bool NativeTrackDeletePrompt(TrackDesignFileRef*)
    {
        return false;
    }
    bool NativeObjectLoadError(const utf8*, size_t, const ObjectEntryDescriptor*, StringId (*)(ObjectType))
    {
        return false;
    }
    bool NativeChangelog(WindowView)
    {
        return false;
    }
    bool NativeOverwritePrompt(std::string_view, std::string_view, LoadSaveAction, LoadSaveType, TrackDesign*)
    {
        return false;
    }
    bool NativeProgressOpen(const std::string&, CloseCallback)
    {
        return false;
    }
    void NativeProgressSet(uint32_t, uint32_t)
    {
    }
    void NativeProgressClose()
    {
    }
    bool NativeNetworkStatusOpen(const std::string&)
    {
        return false;
    }
    void NativeNetworkStatusClose()
    {
    }
    bool NativeResetShortcutsPrompt(const std::function<void()>&)
    {
        return false;
    }
    bool NativeFireStaffPrompt(const Peep*)
    {
        return false;
    }
    bool NativeRideDemolishPrompt(const Ride&, bool)
    {
        return false;
    }
    bool NativeNewCampaign(int16_t)
    {
        return false;
    }
#endif
} // namespace OpenRCT2::Ui
