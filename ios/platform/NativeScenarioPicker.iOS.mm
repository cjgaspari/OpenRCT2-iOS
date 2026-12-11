/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#include "NativeScenarioPicker.iOS.h"

#include <TargetConditionals.h>

#if TARGET_OS_IOS

    #include "NativeChrome.iOS.h"
    #include "chrome-core/ChromeAction.h"
    #include "chrome-core/ChromeSnapshots.h"

    #include <openrct2-ui/UiStringIds.h>
    #include <openrct2-ui/interface/Objective.h>
    #include <openrct2-ui/windows/Windows.h>
    #include <openrct2/Context.h>
    #include <openrct2/Diagnostic.h>
    #include <openrct2/FileClassifier.h>
    #include <openrct2/Game.h>
    #include <openrct2/ParkImporter.h>
    #include <openrct2/audio/Audio.h>
    #include <openrct2/config/Config.h>
    #include <openrct2/core/BackgroundWorker.hpp>
    #include <openrct2/core/FileStream.h>
    #include <openrct2/core/Json.hpp>
    #include <openrct2/drawing/Drawing.h>
    #include <openrct2/drawing/Palette.h>
    #include <openrct2/localisation/Formatter.h>
    #include <openrct2/localisation/Formatting.h>
    #include <openrct2/localisation/StringIds.h>
    #include <openrct2/object/ObjectManager.h>
    #include <openrct2/object/ScenarioMetaObject.h>
    #include <openrct2/park/ParkPreview.h>
    #include <openrct2/rct12/RCT12.h>
    #include <openrct2/scenario/Scenario.h>
    #include <openrct2/scenario/ScenarioCategory.h>
    #include <openrct2/scenario/ScenarioObjective.h>
    #include <openrct2/scenario/ScenarioRepository.h>
    #include <openrct2/scenario/ScenarioSources.h>

    #include <algorithm>
    #include <cstddef>
    #include <iterator>
    #include <optional>
    #include <string>
    #include <utility>
    #include <vector>

namespace OpenRCT2::Ui
{
    namespace
    {
        constexpr int32_t kSourceCount = 10;

        using PickerEntry = Chrome::ScenarioPickerEntry;

        bool gPickerOpen = false;
        int32_t gPreviewScenarioID = -1;
        std::string gSnapshotJSON;
        std::function<void(std::string_view)> gSelectionCallback;
        std::vector<PickerEntry> gEntries;
        BackgroundWorker::Job gPreviewLoadJob;

        const PickerEntry* FindEntry(int32_t scenarioID)
        {
            const auto it = std::find_if(gEntries.begin(), gEntries.end(), [scenarioID](const auto& entry) {
                return entry.id == scenarioID;
            });
            return it == gEntries.end() ? nullptr : &*it;
        }

        void PublishPreview(int32_t scenarioID, const ParkPreview& preview)
        {
            if (!gPickerOpen || scenarioID != gPreviewScenarioID)
            {
                return;
            }

            const auto targetType = Config::Get().interface.scenarioPreviewScreenshots ? PreviewImageType::screenshot
                                                                                       : PreviewImageType::miniMap;
            const PreviewImage* image = nullptr;
            for (const auto& candidate : preview.images)
            {
                if (candidate.type == targetType)
                {
                    image = &candidate;
                    break;
                }
            }

            if (image == nullptr || image->width == 0 || image->height == 0)
            {
                NativeChromeScenarioPickerSetPreview(scenarioID, nullptr, 0, 0, 0);
                return;
            }

            const size_t pixelCount = static_cast<size_t>(image->width) * image->height;
            std::vector<uint8_t> rgba(pixelCount * 4);
            for (size_t index = 0; index < pixelCount; ++index)
            {
                const auto paletteIndex = static_cast<uint8_t>(image->pixels[index]);
                const auto& colour = Drawing::gPalette[paletteIndex];
                rgba[(index * 4) + 0] = colour.red;
                rgba[(index * 4) + 1] = colour.green;
                rgba[(index * 4) + 2] = colour.blue;
                rgba[(index * 4) + 3] = 0xFF;
            }
            NativeChromeScenarioPickerSetPreview(
                scenarioID, rgba.data(), rgba.size(), image->width, image->height);
        }

        ParkPreview LoadMetadataPreview(const PickerEntry& entry)
        {
            SourceDescriptor source{};
            if (!ScenarioSources::TryGetByName(entry.internalName, &source))
            {
                return {};
            }

            auto& objectManager = GetContext()->GetObjectManager();
            auto object = objectManager.LoadTempObject(source.textObjectId, true);
            if (object == nullptr)
            {
                return {};
            }

            auto& scenarioMeta = reinterpret_cast<ScenarioMetaObject&>(*object);
            scenarioMeta.Load();
            ParkPreview preview{};
            preview.images.push_back(scenarioMeta.GetMiniMapImage());
            preview.images.push_back(scenarioMeta.GetPreviewImage());
            scenarioMeta.Unload();
            return preview;
        }

        void RequestPreview(int32_t scenarioID)
        {
            const auto* entry = FindEntry(scenarioID);
            if (entry == nullptr || entry->locked)
            {
                return;
            }

            gPreviewScenarioID = scenarioID;
            if (gPreviewLoadJob.isValid())
            {
                gPreviewLoadJob.cancel();
            }
            NativeChromeScenarioPickerSetPreviewLoading(scenarioID, true);

            ClassifiedFileInfo info;
            if (TryClassifyFile(entry->path, &info) && info.Type == FileType::park)
            {
                const auto path = entry->path;
                auto& worker = GetContext()->GetBackgroundWorker();
                gPreviewLoadJob = worker.addJob(
                    [path]() {
                        try
                        {
                            auto stream = FileStream(path, FileMode::open);
                            auto& objectRepository = GetContext()->GetObjectRepository();
                            auto importer = ParkImporter::CreateParkFile(objectRepository);
                            importer->LoadFromStream(&stream, false, true, path.c_str());
                            return importer->GetParkPreview();
                        }
                        catch (const std::exception& error)
                        {
                            LOG_ERROR("Could not get native scenario preview for \"%s\" due to %s", path.c_str(), error.what());
                            return ParkPreview{};
                        }
                    },
                    [scenarioID](const ParkPreview preview) { PublishPreview(scenarioID, preview); });
                return;
            }

            PublishPreview(scenarioID, LoadMetadataPreview(*entry));
        }

        void ClosePicker()
        {
            if (gPreviewLoadJob.isValid())
            {
                gPreviewLoadJob.cancel();
            }
            gPickerOpen = false;
            gPreviewScenarioID = -1;
            gSnapshotJSON.clear();
            gEntries.clear();
            gSelectionCallback = {};
            NativeChromeScenarioPickerDismiss();
        }

        void StartScenario(int32_t scenarioID)
        {
            const auto* entry = FindEntry(scenarioID);
            if (entry == nullptr || entry->locked || !gSelectionCallback)
            {
                return;
            }

            const auto path = entry->path;
            auto callback = std::move(gSelectionCallback);
            Audio::Play(Audio::SoundId::click1, 0, ContextGetWidth() / 2);
            gFirstTimeSaving = true;
            ClosePicker();
            callback(path);
        }
    } // namespace

    WindowBase* NativeScenarioPickerOpen(std::function<void(std::string_view)> callback)
    {
        if (gPickerOpen)
        {
            NativeChromeScenarioPickerPresent(gSnapshotJSON);
            return nullptr;
        }

        ScenarioRepositoryScan();
        gSelectionCallback = std::move(callback);
        gSnapshotJSON = Chrome::BuildScenarioPickerSnapshotJSON(gEntries);
        gPickerOpen = true;
        NativeChromeScenarioPickerPresent(gSnapshotJSON);
        return nullptr;
    }

    bool NativeScenarioPickerIsOpen()
    {
        return gPickerOpen;
    }

    bool NativeScenarioPickerHandleAction(int32_t code, int32_t extra)
    {
        switch (Chrome::ChromeActionFromCode(code))
        {
            case Chrome::ChromeAction::scenarioStart:
                if (gPickerOpen)
                {
                    StartScenario(extra);
                }
                return true;
            case Chrome::ChromeAction::scenarioCancel:
                if (gPickerOpen)
                {
                    ClosePicker();
                }
                return true;
            case Chrome::ChromeAction::scenarioSource:
                if (gPickerOpen && extra >= 0 && extra < kSourceCount)
                {
                    Config::Get().interface.scenarioSelectLastTab = extra;
                    Config::Save();
                }
                return true;
            case Chrome::ChromeAction::scenarioPreview:
                if (gPickerOpen)
                {
                    RequestPreview(extra);
                }
                return true;
            default:
                return false;
        }
    }

    void NativeScenarioPickerRefreshPresentation()
    {
        if (gPickerOpen)
        {
            NativeChromeScenarioPickerPresent(gSnapshotJSON);
        }
    }
} // namespace OpenRCT2::Ui

#endif // TARGET_OS_IOS
