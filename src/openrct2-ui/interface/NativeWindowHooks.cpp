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

#if OPENRCT2_MAC_GLASS
    #include "../windows/Windows.h"
    #include "FileBrowser.h"
    #include "MacNativeUI.h"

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

extern "C" void OpenRCT2MacNativeErrorToast(const char* message);
#endif

namespace OpenRCT2::Ui
{
#if OPENRCT2_MAC_GLASS
    static CloseCallback gMacProgressOnClose = nullptr;

    bool OpenNativeWindow(WindowClass cls)
    {
        switch (cls)
        {
            // UI Lab titleStartup: native Mac title chrome replaces these.
            case WindowClass::titleMenu:
            case WindowClass::titleVersion:
            case WindowClass::titleOptions:
            case WindowClass::titleLogo:
            case WindowClass::titleExit:
                return OpenRCT2MacUINativeEnabled("titleStartup");
            case WindowClass::assetPacks:
                return OpenRCT2MacNativeAssetPacksPresent();
            case WindowClass::cheats:
                return OpenRCT2MacNativeCheatsPresent();
            case WindowClass::customCurrencyConfig:
                return OpenRCT2MacNativeCustomCurrencyPresent();
            case WindowClass::debugPaint:
                return OpenRCT2MacNativeDebugPaintPresent();
            case WindowClass::recentNews:
                return OpenRCT2MacNativeRecentNewsPresent();
            case WindowClass::options:
                return OpenRCT2MacNativeOptionsPresent();
            case WindowClass::savePrompt:
                return OpenRCT2MacNativeSavePromptPresent();
            case WindowClass::keyboardShortcutList:
                return OpenRCT2MacNativeShortcutKeysPresent();
            case WindowClass::themes:
                return OpenRCT2MacNativeThemesPresent();
            case WindowClass::transparency:
                return OpenRCT2MacNativeTransparencyPresent();
            case WindowClass::viewClipping:
                return OpenRCT2MacNativeViewClippingPresent();
            default:
                return false;
        }
    }

    bool NativeErrorToast(std::string_view buffer)
    {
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
    }

    bool NativeTextInput(
        WindowBase* callWindow, WidgetIndex callWidget, StringId title, StringId description, const Formatter& descriptionArgs,
        const utf8* existingText, int32_t maxLength)
    {
        const char* titleStr = LanguageGetString(title);
        const auto descStr = FormatStringIDLegacy(description, descriptionArgs.Data());
        const size_t cap = static_cast<size_t>(std::max(maxLength, 1)) + 1;
        std::vector<char> buf(cap);
        const int32_t ok = OpenRCT2MacNativeTextInput(
            titleStr != nullptr ? titleStr : "", descStr.c_str(), existingText != nullptr ? existingText : "", buf.data(),
            buf.size());
        if (ok == 1 && callWindow != nullptr)
        {
            callWindow->onTextInput(callWidget, buf.data());
        }
        return true;
    }

    bool NativeTextInput(
        std::string_view title, std::string_view description, std::string_view initialValue, size_t maxLength,
        const std::function<void(std::string_view)>& callback, const std::function<void()>& cancelCallback)
    {
        const size_t cap = std::max(maxLength, size_t{ 1 }) + 1;
        std::vector<char> buf(cap);
        const int32_t ok = OpenRCT2MacNativeTextInput(
            std::string(title).c_str(), std::string(description).c_str(), std::string(initialValue).c_str(), buf.data(),
            buf.size());
        if (ok == 1)
        {
            if (callback)
                callback(buf.data());
        }
        else if (cancelCallback)
        {
            cancelCallback();
        }
        return true;
    }

    bool NativeTrackDeletePrompt(TrackDesignFileRef* tdFileRef)
    {
        if (tdFileRef == nullptr)
            return false;

        char message[512];
        std::snprintf(
            message, sizeof(message), "Are you sure you want to permanently delete \"%s\"?", tdFileRef->name.c_str());
        const int32_t choice = OpenRCT2MacNativeAlertConfirm("Delete File", message, "Delete", "Cancel", nullptr);
        if (choice == 0)
        {
            const auto tdPath = tdFileRef->path;
            if (TrackRepositoryDelete(tdPath))
            {
                GetWindowManager()->CloseByClass(WindowClass::manageTrackDesign);
                Windows::WindowTrackDesignListReloadTracks();
            }
            else
            {
                ContextShowError(STR_CANT_DELETE_TRACK_DESIGN, STR_FILE_IS_WRITE_PROTECTED_OR_LOCKED, {});
            }
        }
        return true;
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
        return OpenRCT2MacNativeObjectLoadErrorPresent(path != nullptr ? path : "", rows.str().c_str());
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
        return OpenRCT2MacNativeChangelogPresent(p);
    }

    bool NativeOverwritePrompt(
        std::string_view name, std::string_view path, LoadSaveAction action, LoadSaveType type, TrackDesign* trackDesign)
    {
        char message[512];
        std::snprintf(
            message, sizeof(message), "\"%.*s\" already exists. Overwrite it?", static_cast<int>(name.size()), name.data());
        const int32_t choice = OpenRCT2MacNativeAlertConfirm("Overwrite File", message, "Overwrite", "Cancel", nullptr);
        if (choice == 0)
        {
            FileBrowser::Select(std::string(path).c_str(), action, type, trackDesign);
        }
        return true;
    }

    bool NativeProgressOpen(const std::string& text, CloseCallback onClose)
    {
        gMacProgressOnClose = onClose;
        return OpenRCT2MacNativeProgressPresent(text.c_str());
    }

    void NativeProgressSet(uint32_t currentProgress, uint32_t totalCount)
    {
        OpenRCT2MacNativeProgressSet(currentProgress, totalCount);
    }

    void NativeProgressClose()
    {
        gMacProgressOnClose = nullptr;
        OpenRCT2MacNativeProgressClose();
    }

    bool NativeNetworkStatusOpen(const std::string& text)
    {
        return OpenRCT2MacNativeNetworkStatusPresent(text.c_str());
    }

    void NativeNetworkStatusClose()
    {
        OpenRCT2MacNativeNetworkStatusClose();
    }

    bool NativeResetShortcutsPrompt(const std::function<void()>& resetActiveTab)
    {
        const int32_t choice = OpenRCT2MacNativeAlertConfirm(
            "Reset Shortcuts", "Reset all shortcuts on the active tab to defaults?", "Reset", "Cancel", nullptr);
        if (choice == 0 && resetActiveTab)
        {
            resetActiveTab();
        }
        return true;
    }

    bool NativeFireStaffPrompt(const Peep* peep)
    {
        return peep != nullptr && OpenRCT2MacNativeFireStaffPresent(static_cast<uint16_t>(peep->id.ToUnderlying()));
    }

    bool NativeRideDemolishPrompt(const Ride& ride, bool refurbish)
    {
        return OpenRCT2MacNativeDemolishRidePresent(static_cast<uint16_t>(ride.id.ToUnderlying()), refurbish);
    }

    bool NativeNewCampaign(int16_t campaignType)
    {
        return OpenRCT2MacNativeNewCampaignPresent(campaignType);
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
