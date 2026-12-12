/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#include "NativeLoadSave.iOS.h"

#include <TargetConditionals.h>

#if TARGET_OS_IOS

    #include "NativeChrome.iOS.h"
    #include "chrome-core/ChromeAction.h"
    #include "chrome-core/ChromePanels.h"
    #include "chrome-core/ChromeSnapshots.h"

    #include <openrct2-ui/interface/FileBrowser.h>
    #include <openrct2/Context.h>
    #include <openrct2/Game.h>
    #include <openrct2/audio/Audio.h>
    #include <openrct2/core/FileScanner.h>
    #include <openrct2/core/Json.hpp>
    #include <openrct2/core/Path.hpp>
    #include <openrct2/core/String.hpp>
    #include <openrct2/interface/WindowTypes.h>
    #include <openrct2/platform/Platform.h>
    #include <openrct2/scenario/Scenario.h>

    #include <algorithm>
    #include <cstdio>
    #include <string>
    #include <vector>

using namespace OpenRCT2::Ui::FileBrowser;

namespace OpenRCT2::Ui
{
    namespace
    {
        bool gOpen = false;
        bool gIsSave = false;
        LoadSaveAction gAction{};
        LoadSaveType gType{};
        TrackDesign* gTrackDesign = nullptr;
        u8string gDirectory;
        u8string gExtension;
        std::vector<u8string> gPaths;
        std::string gSnapshotJSON;

        std::string BuildSnapshotJSON()
        {
            Chrome::LoadSaveSnapshotRequest request;
            request.directory = gDirectory;
            request.filterPattern = GetFilterPatternByType(gType, gIsSave, gTrackDesign);
            request.isSave = gIsSave;
            request.defaultName = Chrome::DefaultParkSaveName();
            return Chrome::BuildLoadSaveSnapshotJSON(request, gPaths);
        }

        void ClosePicker()
        {
            gOpen = false;
            gPaths.clear();
            gSnapshotJSON.clear();
            NativeChromeLoadSaveDismiss();
        }

        // Takes the path by value: ClosePicker() clears gPaths, so a reference
        // into it would dangle before Select() reads the path.
        void CommitPath(u8string path)
        {
            Audio::Play(Audio::SoundId::click1, 0, ContextGetWidth() / 2);
            const auto action = gAction;
            const auto type = gType;
            auto* trackDesign = gTrackDesign;
            ClosePicker();
            Select(path.c_str(), action, type, trackDesign);
            UnregisterJSCallback();
        }

        void SelectEntry(int32_t index)
        {
            if (index < 0 || static_cast<size_t>(index) >= gPaths.size())
            {
                return;
            }
            CommitPath(gPaths[static_cast<size_t>(index)]);
        }

        void CommitTypedName()
        {
            char buffer[512] = { 0 };
            if (!NativeChromeLoadSaveCopyPendingName(buffer, sizeof(buffer)))
            {
                return;
            }
            u8string name = String::trim(buffer);
            if (name.empty())
            {
                return;
            }
            const auto path = Path::Combine(gDirectory, Path::WithExtension(name, gExtension));
            CommitPath(path);
        }

        void Cancel()
        {
            InvokeCallback(ModalResult::cancel, "");
            UnregisterJSCallback();
            ClosePicker();
        }
    } // namespace

    bool NativeLoadSaveOpen(
        LoadSaveAction action, LoadSaveType type, std::string_view defaultPath, NativeLoadSaveCallback callback,
        bool isJsCallback, TrackDesign* trackDesign)
    {
        (void)defaultPath;
        // UI Lab: saved games can fall back to the classic browser, as on the Mac.
        if (type == LoadSaveType::park
            && !Chrome::NativeSurfaceEnabled(action == LoadSaveAction::save ? "savePark" : "loadPark"))
        {
            return false;
        }
        gAction = action;
        gType = type;
        gTrackDesign = trackDesign;
        gIsSave = action == LoadSaveAction::save;
        gDirectory = GetDir(type);
        gExtension = RemovePatternWildcard(String::split(GetFilterPatternByType(type, gIsSave, trackDesign), ";").front());
        if (gExtension.empty())
        {
            gExtension = u8".park";
        }

        RegisterCallback(std::move(callback), isJsCallback);
        gSnapshotJSON = BuildSnapshotJSON();
        gOpen = true;
        NativeChromeLoadSavePresent(gSnapshotJSON);
        return true;
    }

    bool NativeLoadSaveIsOpen()
    {
        return gOpen;
    }

    bool NativeLoadSaveHandleAction(int32_t code, int32_t extra)
    {
        switch (Chrome::ChromeActionFromCode(code))
        {
            case Chrome::ChromeAction::loadSaveSelect:
                if (gOpen)
                {
                    SelectEntry(extra);
                }
                return true;
            case Chrome::ChromeAction::loadSaveCommit:
                if (gOpen && gIsSave)
                {
                    CommitTypedName();
                }
                return true;
            case Chrome::ChromeAction::loadSaveCancel:
                if (gOpen)
                {
                    Cancel();
                }
                return true;
            default:
                return false;
        }
    }
} // namespace OpenRCT2::Ui

#endif // TARGET_OS_IOS
