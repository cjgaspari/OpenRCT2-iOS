/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#if defined(__APPLE__) && defined(__MACH__)
    #include <TargetConditionals.h>
#endif

#if defined(__APPLE__) && defined(__MACH__) && TARGET_OS_OSX

#include "MacNativeUI.h"

#include <cmath>
#include <openrct2-ui/interface/Window.h>
#include <openrct2-ui/windows/Windows.h>
#include <openrct2-ui/UiContext.h>
#include <openrct2/ride/Ride.h>
#include <openrct2/Context.h>
#include <openrct2/localisation/Language.h>
#include <openrct2/Game.h>
#include <openrct2/GameState.h>
#include <openrct2/OpenRCT2.h>
#include <openrct2/PlatformEnvironment.h>
#include <openrct2/Version.h>
#include <openrct2/interface/Window.h>
#include <openrct2/ui/UiContext.h>
#include <openrct2/actions/GameActionRunner.h>
#include <openrct2/audio/Audio.h>
#include <openrct2/config/Config.h>
#include <openrct2/core/EnumUtils.hpp>
#include <openrct2/core/File.h>
#include <openrct2/drawing/Drawing.h>
#include <openrct2/drawing/Drawing.Screen.h>
#include <openrct2/drawing/Palette.h>
#include <openrct2/ui/WindowManager.h>
#include <openrct2/interface/Viewport.h>
#include "MacViewportFlagBits.h"
#include "chrome-core/ChromeActionRouter.h"
#include <openrct2/network/Network.h>
#include <openrct2/object/ObjectManager.h>
#include <openrct2/paint/Paint.h>
#include <openrct2/paint/tile_element/Paint.TileElement.h>
#include <openrct2/windows/Intent.h>
#include <openrct2/world/Map.h>
#include <openrct2/world/MapSelection.h>
#include <openrct2/world/Park.h>
#include <openrct2/scenes/title/TitleScene.h>
#include <openrct2/interface/WindowClasses.h>
#include <cstring>

#include <algorithm>
#include <cstdio>
#include <memory>
#include <pthread.h>
#include <sstream>
#include <string>
#include <vector>

#import <Foundation/Foundation.h>

using namespace OpenRCT2;
using namespace OpenRCT2::Ui;
using namespace OpenRCT2::Ui::Windows;

extern "C" int32_t OpenRCT2MacNativeAlertConfirm(
    const char* title, const char* message, const char* button0, const char* button1, const char* button2);

extern "C" bool OpenRCT2MacNativeGlassStyleLabShow(void);
extern "C" bool OpenRCT2MacNativeUILabShow(void);
extern "C" bool OpenRCT2MacUINativeEnabled(const char* surfaceId);

// The native panels (Options, Cheats, Themes, news, prompts, ...) moved to the
// shared chrome core: shared/chrome-core/ChromePanels.{h,cpp}.

bool OpenRCT2MacNativeGlassStyleLabPresent(void)
{
    return OpenRCT2MacNativeGlassStyleLabShow();
}

bool OpenRCT2MacNativeUILabPresent(void)
{
    return OpenRCT2MacNativeUILabShow();
}

static bool MacNativeIsMainThread()
{
    return pthread_main_np() != 0;
}

// ---------------------------------------------------------------------------
// Title browsers: scenario select + load park (Liquid Glass)
// ---------------------------------------------------------------------------

#include <openrct2-ui/UiStringIds.h>
#include <openrct2-ui/interface/FileBrowser.h>
#include <openrct2-ui/interface/Objective.h>
#include <openrct2/Diagnostic.h>
#include <openrct2/FileClassifier.h>
#include <openrct2/ParkImporter.h>
#include <openrct2/core/BackgroundWorker.hpp>
#include <openrct2/core/FileScanner.h>
#include <openrct2/core/FileStream.h>
#include <openrct2/core/Path.hpp>
#include <openrct2/drawing/Drawing.h>
#include <openrct2/localisation/Formatting.h>
#include <openrct2/object/ObjectManager.h>
#include <openrct2/object/ScenarioMetaObject.h>
#include <openrct2/park/ParkPreview.h>
#include <openrct2/platform/Platform.h>
#include <openrct2/rct12/RCT12.h>
#include <openrct2/scenario/ScenarioCategory.h>
#include <openrct2/scenario/ScenarioObjective.h>
#include <openrct2/scenario/ScenarioRepository.h>
#include <openrct2/scenario/ScenarioSources.h>
#include <cctype>
#include <cstring>
#include <functional>
#include <optional>

extern "C" bool OpenRCT2MacNativeScenarioSelectShow(void);
extern "C" bool OpenRCT2MacNativeLoadParkShow(void);
extern "C" bool OpenRCT2MacNativeSaveParkShow(void);
extern "C" void OpenRCT2MacNativeScenarioPreviewLoading(int32_t row);
extern "C" void OpenRCT2MacNativeScenarioPreviewReady(int32_t row, const uint8_t* rgba, int32_t width, int32_t height);

namespace
{
    constexpr int32_t kMacScenarioTabCount = 10;
    constexpr int32_t kMacInitialUnlocked = 5;

    constexpr StringId kMacScenarioOriginStringIds[] = {
        STR_SCENARIO_CATEGORY_RCT1,        STR_SCENARIO_CATEGORY_RCT1_AA,    STR_SCENARIO_CATEGORY_RCT1_LL,
        STR_SCENARIO_CATEGORY_RCT2,        STR_SCENARIO_CATEGORY_RCT2_WW,    STR_SCENARIO_CATEGORY_RCT2_TT,
        STR_SCENARIO_CATEGORY_UCES,        STR_SCENARIO_CATEGORY_REAL_PARKS, STR_SCENARIO_CATEGORY_EXTRAS_PARKS,
        STR_SCENARIO_CATEGORY_OTHER_PARKS,
    };

    enum class MacScenarioRowKind : int32_t
    {
        heading = 0,
        scenario = 1,
    };

    struct MacScenarioRow
    {
        MacScenarioRowKind kind{};
        std::string name;
        std::string details;
        std::string path;
        std::string internalName;
        bool locked{};
    };

    struct MacSaveFileRow
    {
        std::string name;
        std::string path;
        std::string date;
        time_t modified{};
    };

    std::function<void(std::string_view)> gMacScenarioCallback;
    int32_t gMacScenarioActiveTab = 0;
    uint32_t gMacScenarioVisibleTabs = 0;
    std::vector<MacScenarioRow> gMacScenarioRows;
    BackgroundWorker::Job gMacPreviewJob;
    int32_t gMacPreviewRow = -1;

    std::vector<MacSaveFileRow> gMacSaveFiles;
    std::string gMacSaveDefaultName;

    std::string MacPlain(std::string_view text)
    {
        auto s = RCT12RemoveFormattingUTF8(text);
        // Strip leftover {BLACK}/{WHITE}/… tags FormatString may leave behind.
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
        // Leaked colour-name prefixes (e.g. "BLACKTo have 1000 guests…").
        static constexpr const char* kColourNames[] = {
            "BLACK", "GREY", "GRAY", "WHITE", "RED",     "GREEN", "YELLOW", "TOPAZ",
            "CELADON", "BABYBLUE", "PALELAVENDER", "PALEGOLD", "LIGHTPINK", "PEARLAQUA", "PALESILVER",
        };
        for (const char* name : kColourNames)
        {
            const size_t n = std::strlen(name);
            while (s.size() >= n && s.compare(0, n, name) == 0)
            {
                // Only strip when glued to following text (BLACKTo → To).
                if (s.size() > n && std::isupper(static_cast<unsigned char>(s[n])))
                    s.erase(0, n);
                else
                    break;
            }
        }
        // Leaked `{NEWLINE}` tokens after format strip.
        for (;;)
        {
            const auto pos = s.find("NEWLINE");
            if (pos == std::string::npos)
                break;
            s.replace(pos, 7, "\n");
        }
        return s;
    }

    std::string MacStringId(StringId id)
    {
        if (const char* s = LanguageGetString(id); s != nullptr)
            return MacPlain(s);
        return {};
    }

    std::string MacScenarioObjective(const ScenarioIndexEntry& scenario)
    {
        const auto objectiveIndex = EnumValue(scenario.ObjectiveType);
        if (objectiveIndex >= static_cast<int32_t>(std::size(kObjectiveNames)))
            return {};
        Scenario::Objective objective = {
            .Type = scenario.ObjectiveType,
            .Year = scenario.ObjectiveArg1,
            .NumGuests = static_cast<uint16_t>(scenario.ObjectiveArg3),
            .Currency = scenario.ObjectiveArg2,
        };
        Formatter ft;
        formatObjective(ft, objective);
        return MacPlain(FormatStringIDLegacy(kObjectiveNames[objectiveIndex], ft.Data()));
    }

    void MacScenarioRebuildTabs()
    {
        gMacScenarioVisibleTabs = 0;
        const size_t count = ScenarioRepositoryGetCount();
        for (size_t i = 0; i < count; i++)
        {
            if (const auto* sc = ScenarioRepositoryGetByIndex(i); sc != nullptr)
                gMacScenarioVisibleTabs |= 1u << static_cast<uint8_t>(sc->SourceGame);
        }
        if (gMacScenarioVisibleTabs & (1u << Config::Get().interface.scenarioSelectLastTab))
            gMacScenarioActiveTab = Config::Get().interface.scenarioSelectLastTab;
        else
        {
            for (int32_t i = 0; i < kMacScenarioTabCount; i++)
            {
                if (gMacScenarioVisibleTabs & (1u << i))
                {
                    gMacScenarioActiveTab = i;
                    break;
                }
            }
        }
    }

    bool MacScenarioLockingEnabled()
    {
        return Config::Get().general.scenarioUnlockingEnabled && gMacScenarioActiveTab < 6;
    }

    void MacScenarioRebuildRows()
    {
        gMacScenarioRows.clear();
        const size_t count = ScenarioRepositoryGetCount();
        int32_t numUnlocks = kMacInitialUnlocked;
        const uint32_t rct1Required = (1u << SC_MEGA_PARK) - 1;
        uint32_t rct1Completed = 0;
        std::optional<size_t> megaIdx;
        std::optional<Scenario::Category> currentHeading;

        for (size_t i = 0; i < count; i++)
        {
            const ScenarioIndexEntry* scenario = ScenarioRepositoryGetByIndex(i);
            if (scenario == nullptr || static_cast<uint8_t>(scenario->SourceGame) != gMacScenarioActiveTab)
                continue;

            if (gMacScenarioActiveTab != EnumValue(ScenarioSource::real)
                && (!currentHeading.has_value() || currentHeading.value() != scenario->Category))
            {
                currentHeading = scenario->Category;
                MacScenarioRow header;
                header.kind = MacScenarioRowKind::heading;
                header.name = MacStringId(Scenario::kScenarioCategoryStringIds[EnumValue(scenario->Category)]);
                gMacScenarioRows.push_back(std::move(header));
            }

            MacScenarioRow row;
            row.kind = MacScenarioRowKind::scenario;
            row.name = MacPlain(scenario->Name.empty() ? scenario->InternalName : scenario->Name);
            row.details = MacScenarioObjective(*scenario);
            if (!scenario->Details.empty())
            {
                if (!row.details.empty())
                    row.details += "\n";
                row.details += MacPlain(scenario->Details);
            }
            row.path = scenario->Path;
            row.internalName = scenario->InternalName;
            if (MacScenarioLockingEnabled())
            {
                row.locked = numUnlocks <= 0;
                if (scenario->Highscore == nullptr)
                    numUnlocks--;
                else if (scenario->ScenarioId < SC_MEGA_PARK)
                    rct1Completed |= 1u << scenario->ScenarioId;
                if (scenario->ScenarioId == SC_MEGA_PARK)
                    megaIdx = gMacScenarioRows.size();
            }
            gMacScenarioRows.push_back(std::move(row));
        }

        if (megaIdx.has_value() && megaIdx.value() < gMacScenarioRows.size())
        {
            const bool megaLocked = (rct1Completed & rct1Required) != rct1Required;
            gMacScenarioRows[*megaIdx].locked = megaLocked;
            if (megaLocked && Config::Get().general.scenarioHideMegaPark)
                gMacScenarioRows.erase(gMacScenarioRows.begin() + static_cast<std::ptrdiff_t>(*megaIdx));
        }
    }

    void MacSaveRebuildList()
    {
        gMacSaveFiles.clear();
        const auto dir = FileBrowser::GetDir(LoadSaveType::park);
        if (dir.empty() || !Path::DirectoryExists(dir))
            return;

        const auto pattern = Path::Combine(dir, "*.park");
        auto scanner = Path::scanDirectory(pattern, false);
        while (scanner->next())
        {
            MacSaveFileRow row;
            row.path = scanner->getPath();
            row.name = Path::GetFileNameWithoutExtension(row.path);
            row.modified = Platform::FileGetModifiedTime(row.path.c_str());
            row.date = Platform::FormatShortDate(row.modified) + " " + Platform::FormatTime(row.modified);
            gMacSaveFiles.push_back(std::move(row));
        }

        std::sort(gMacSaveFiles.begin(), gMacSaveFiles.end(), [](const MacSaveFileRow& a, const MacSaveFileRow& b) {
            return a.modified > b.modified;
        });
    }
} // namespace

bool OpenRCT2MacNativeScenarioSelectPresent(void)
{
    if (!OpenRCT2MacUINativeEnabled("scenarioSelect"))
        return false;
    if (!MacNativeIsMainThread())
        return false;
    ScenarioRepositoryScan();
    MacScenarioRebuildTabs();
    MacScenarioRebuildRows();
    return OpenRCT2MacNativeScenarioSelectShow();
}

bool OpenRCT2::Ui::MacNativeScenarioSelectOpen(std::function<void(std::string_view)> callback)
{
    gMacScenarioCallback = std::move(callback);
    return OpenRCT2MacNativeScenarioSelectPresent();
}

extern "C" int32_t OpenRCT2MacNativeScenarioTabCount(void)
{
    return kMacScenarioTabCount;
}

extern "C" bool OpenRCT2MacNativeScenarioTabVisible(int32_t tab)
{
    if (tab < 0 || tab >= kMacScenarioTabCount)
        return false;
    return (gMacScenarioVisibleTabs & (1u << tab)) != 0;
}

extern "C" void OpenRCT2MacNativeScenarioTabName(int32_t tab, char* out, size_t outLen)
{
    if (out == nullptr || outLen == 0)
        return;
    out[0] = '\0';
    if (tab < 0 || tab >= kMacScenarioTabCount)
        return;
    std::snprintf(out, outLen, "%s", MacStringId(kMacScenarioOriginStringIds[tab]).c_str());
}

extern "C" int32_t OpenRCT2MacNativeScenarioGetActiveTab(void)
{
    return gMacScenarioActiveTab;
}

extern "C" void OpenRCT2MacNativeScenarioSetActiveTab(int32_t tab)
{
    if (tab < 0 || tab >= kMacScenarioTabCount)
        return;
    if ((gMacScenarioVisibleTabs & (1u << tab)) == 0)
        return;
    gMacScenarioActiveTab = tab;
    Config::Get().interface.scenarioSelectLastTab = tab;
    Config::Save();
    MacScenarioRebuildRows();
}

extern "C" int32_t OpenRCT2MacNativeScenarioRowCount(void)
{
    return static_cast<int32_t>(gMacScenarioRows.size());
}

extern "C" int32_t OpenRCT2MacNativeScenarioRowKind(int32_t row)
{
    if (row < 0 || static_cast<size_t>(row) >= gMacScenarioRows.size())
        return 0;
    return static_cast<int32_t>(gMacScenarioRows[static_cast<size_t>(row)].kind);
}

extern "C" void OpenRCT2MacNativeScenarioRowName(int32_t row, char* out, size_t outLen)
{
    if (out == nullptr || outLen == 0)
        return;
    out[0] = '\0';
    if (row < 0 || static_cast<size_t>(row) >= gMacScenarioRows.size())
        return;
    std::snprintf(out, outLen, "%s", gMacScenarioRows[static_cast<size_t>(row)].name.c_str());
}

extern "C" void OpenRCT2MacNativeScenarioRowDetails(int32_t row, char* out, size_t outLen)
{
    if (out == nullptr || outLen == 0)
        return;
    out[0] = '\0';
    if (row < 0 || static_cast<size_t>(row) >= gMacScenarioRows.size())
        return;
    std::snprintf(out, outLen, "%s", gMacScenarioRows[static_cast<size_t>(row)].details.c_str());
}

extern "C" bool OpenRCT2MacNativeScenarioRowLocked(int32_t row)
{
    if (row < 0 || static_cast<size_t>(row) >= gMacScenarioRows.size())
        return true;
    return gMacScenarioRows[static_cast<size_t>(row)].locked;
}

extern "C" bool OpenRCT2MacNativeScenarioSelectRow(int32_t row)
{
    if (row < 0 || static_cast<size_t>(row) >= gMacScenarioRows.size())
        return false;
    const auto& item = gMacScenarioRows[static_cast<size_t>(row)];
    if (item.kind != MacScenarioRowKind::scenario || item.locked || item.path.empty())
        return false;
    if (gMacScenarioCallback)
        gMacScenarioCallback(item.path);
    return true;
}

namespace
{
    void MacPublishScenarioPreview(int32_t row, const ParkPreview& preview)
    {
        if (row != gMacPreviewRow)
            return;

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
            OpenRCT2MacNativeScenarioPreviewReady(row, nullptr, 0, 0);
            return;
        }

        const size_t pixelCount = static_cast<size_t>(image->width) * image->height;
        std::vector<uint8_t> rgba(pixelCount * 4);
        for (size_t index = 0; index < pixelCount; ++index)
        {
            const auto paletteIndex = static_cast<uint8_t>(image->pixels[index]);
            const auto& colour = OpenRCT2::Drawing::gPalette[paletteIndex];
            rgba[(index * 4) + 0] = colour.red;
            rgba[(index * 4) + 1] = colour.green;
            rgba[(index * 4) + 2] = colour.blue;
            rgba[(index * 4) + 3] = 0xFF;
        }
        OpenRCT2MacNativeScenarioPreviewReady(
            row, rgba.data(), static_cast<int32_t>(image->width), static_cast<int32_t>(image->height));
    }

    ParkPreview MacLoadMetadataPreview(const MacScenarioRow& entry)
    {
        SourceDescriptor source{};
        if (!ScenarioSources::TryGetByName(entry.internalName, &source))
            return {};

        auto& objectManager = GetContext()->GetObjectManager();
        auto object = objectManager.LoadTempObject(source.textObjectId, true);
        if (object == nullptr)
            return {};

        auto& scenarioMeta = reinterpret_cast<ScenarioMetaObject&>(*object);
        scenarioMeta.Load();
        ParkPreview preview{};
        preview.images.push_back(scenarioMeta.GetMiniMapImage());
        preview.images.push_back(scenarioMeta.GetPreviewImage());
        scenarioMeta.Unload();
        return preview;
    }
} // namespace

extern "C" void OpenRCT2MacNativeScenarioRequestPreview(int32_t row)
{
    if (row < 0 || static_cast<size_t>(row) >= gMacScenarioRows.size())
        return;
    const auto& entry = gMacScenarioRows[static_cast<size_t>(row)];
    if (entry.kind != MacScenarioRowKind::scenario || entry.locked)
        return;

    gMacPreviewRow = row;
    if (gMacPreviewJob.isValid())
        gMacPreviewJob.cancel();
    OpenRCT2MacNativeScenarioPreviewLoading(row);

    ClassifiedFileInfo info;
    if (TryClassifyFile(entry.path, &info) && info.Type == FileType::park)
    {
        const auto path = entry.path;
        auto& worker = GetContext()->GetBackgroundWorker();
        gMacPreviewJob = worker.addJob(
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
                    LOG_ERROR(
                        "Could not get Mac scenario preview for \"%s\" due to %s", path.c_str(), error.what());
                    return ParkPreview{};
                }
            },
            [row](const ParkPreview preview) { MacPublishScenarioPreview(row, preview); });
        return;
    }

    MacPublishScenarioPreview(row, MacLoadMetadataPreview(entry));
}

bool OpenRCT2MacNativeLoadParkPresent(void)
{
    if (!OpenRCT2MacUINativeEnabled("loadPark"))
        return false;
    if (!MacNativeIsMainThread())
        return false;
    MacSaveRebuildList();
    return OpenRCT2MacNativeLoadParkShow();
}

bool OpenRCT2MacNativeSaveParkPresent(void)
{
    if (!OpenRCT2MacUINativeEnabled("savePark"))
        return false;
    if (!MacNativeIsMainThread())
        return false;
    MacSaveRebuildList();
    return OpenRCT2MacNativeSaveParkShow();
}

bool OpenRCT2::Ui::MacNativeLoadParkOpen(
    std::function<void(OpenRCT2::ModalResult, std::string_view)> callback, bool isJsCallback)
{
    FileBrowser::RegisterCallback(std::move(callback), isJsCallback);
    return OpenRCT2MacNativeLoadParkPresent();
}

bool OpenRCT2::Ui::MacNativeSaveParkOpen(
    std::string_view defaultPath, std::function<void(OpenRCT2::ModalResult, std::string_view)> callback, bool isJsCallback)
{
    // Prefer bare filename for the text field; fall back to park name when empty.
    if (!defaultPath.empty())
    {
        gMacSaveDefaultName = Path::GetFileNameWithoutExtension(u8string(defaultPath));
        if (gMacSaveDefaultName.empty())
            gMacSaveDefaultName = u8string(defaultPath);
    }
    else
    {
        gMacSaveDefaultName = getGameState().park.name;
    }
    FileBrowser::RegisterCallback(std::move(callback), isJsCallback);
    return OpenRCT2MacNativeSaveParkPresent();
}

extern "C" void OpenRCT2MacNativeSaveFileRefresh(void)
{
    MacSaveRebuildList();
}

extern "C" int32_t OpenRCT2MacNativeSaveFileCount(void)
{
    return static_cast<int32_t>(gMacSaveFiles.size());
}

extern "C" void OpenRCT2MacNativeSaveFileGetName(int32_t index, char* out, size_t outLen)
{
    if (out == nullptr || outLen == 0)
        return;
    out[0] = '\0';
    if (index < 0 || static_cast<size_t>(index) >= gMacSaveFiles.size())
        return;
    std::snprintf(out, outLen, "%s", gMacSaveFiles[static_cast<size_t>(index)].name.c_str());
}

extern "C" void OpenRCT2MacNativeSaveFileGetDate(int32_t index, char* out, size_t outLen)
{
    if (out == nullptr || outLen == 0)
        return;
    out[0] = '\0';
    if (index < 0 || static_cast<size_t>(index) >= gMacSaveFiles.size())
        return;
    std::snprintf(out, outLen, "%s", gMacSaveFiles[static_cast<size_t>(index)].date.c_str());
}

extern "C" bool OpenRCT2MacNativeSaveFileLoad(int32_t index)
{
    if (index < 0 || static_cast<size_t>(index) >= gMacSaveFiles.size())
        return false;
    FileBrowser::Select(gMacSaveFiles[static_cast<size_t>(index)].path.c_str(), LoadSaveAction::load, LoadSaveType::park, nullptr);
    return true;
}

extern "C" void OpenRCT2MacNativeSaveFileGetDefaultName(char* out, size_t outLen)
{
    if (out == nullptr || outLen == 0)
        return;
    std::snprintf(out, outLen, "%s", gMacSaveDefaultName.c_str());
}

namespace
{
    bool MacSaveParkCommit(const u8string& fileName)
    {
        if (fileName.empty() || !FileBrowser::IsValidPath(fileName.c_str()))
        {
            ContextShowError(STR_ERROR_INVALID_CHARACTERS, kStringIdNone, {});
            return false;
        }

        const auto dir = FileBrowser::GetDir(LoadSaveType::park);
        const auto path = Path::WithExtension(Path::Combine(dir, fileName), ".park");
        if (File::Exists(path))
        {
            char message[512];
            std::snprintf(
                message, sizeof(message), "\"%s\" already exists. Overwrite it?", fileName.c_str());
            // Keep panel open when Cancel — match classic overwrite prompt.
            if (OpenRCT2MacNativeAlertConfirm("Overwrite File", message, "Overwrite", "Cancel", nullptr) != 0)
                return false;
        }

        FileBrowser::Select(path.c_str(), LoadSaveAction::save, LoadSaveType::park, nullptr);
        return true;
    }
} // namespace

extern "C" bool OpenRCT2MacNativeSaveFileSave(const char* name)
{
    if (name == nullptr)
        return false;
    return MacSaveParkCommit(u8string(name));
}

extern "C" bool OpenRCT2MacNativeSaveFileSaveIndex(int32_t index)
{
    if (index < 0 || static_cast<size_t>(index) >= gMacSaveFiles.size())
        return false;
    return MacSaveParkCommit(gMacSaveFiles[static_cast<size_t>(index)].name);
}

extern "C" bool OpenRCT2MacShouldCreateDesktopChromeWindows(void)
{
    // Called from JobPool workers via WindowGetTopToolbarOffset — read
    // UserDefaults directly; never touch Swift MainActor helpers here.
    @autoreleasepool
    {
        NSUserDefaults* defaults = NSUserDefaults.standardUserDefaults;
        NSString* key = @"openrct2.mac.ui.native.parkChrome";
        if ([defaults objectForKey:key] == nil)
            return false; // default: native glass HUD → no classic toolbars
        return ![defaults boolForKey:key];
    }
}

extern "C" int32_t OpenRCT2MacLiquidGlassChromeTopInset(void)
{
    @autoreleasepool
    {
        NSUserDefaults* defaults = NSUserDefaults.standardUserDefaults;
        NSString* key = @"openrct2.mac.ui.native.parkChrome";
        const bool nativePark = ([defaults objectForKey:key] == nil) || [defaults boolForKey:key];
        if (!nativePark)
            return 0;
        // Glass chrome scale (1.0 = current default / minimum). Independent of window_scale.
        double scale = [defaults doubleForKey:@"openrct2.mac.ui.glassChromeScale"];
        if (scale < 1.0)
            scale = 1.0;
        if (scale > 2.0)
            scale = 2.0;
        return static_cast<int32_t>(std::lround(72.0 * scale));
    }
}

extern "C" void OpenRCT2MacUINotifySurfaceChanged(const char* surfaceId)
{
    if (surfaceId == nullptr)
        return;

    auto* windowMgr = Ui::GetWindowManager();
    if (windowMgr == nullptr)
        return;

    if (std::strcmp(surfaceId, "titleStartup") == 0)
    {
        windowMgr->CloseByClass(WindowClass::titleMenu);
        windowMgr->CloseByClass(WindowClass::titleExit);
        windowMgr->CloseByClass(WindowClass::titleOptions);
        windowMgr->CloseByClass(WindowClass::titleLogo);
        windowMgr->CloseByClass(WindowClass::titleVersion);
        if (gLegacyScene == LegacyScene::titleSequence)
            TitleCreateWindows();
        return;
    }

    if (std::strcmp(surfaceId, "parkChrome") == 0)
    {
        if (gLegacyScene == LegacyScene::titleSequence)
            return;
        if (OpenRCT2MacShouldCreateDesktopChromeWindows())
        {
            ContextOpenWindow(WindowClass::topToolbar);
            ContextOpenWindow(WindowClass::gameStatusBar);
            ContextOpenWindow(WindowClass::parkInfoPanel);
            ContextOpenWindow(WindowClass::dateInfoPanel);
        }
        else
        {
            windowMgr->CloseByClass(WindowClass::topToolbar);
            windowMgr->CloseByClass(WindowClass::gameStatusBar);
            windowMgr->CloseByClass(WindowClass::newsTicker);
            windowMgr->CloseByClass(WindowClass::parkInfoPanel);
            windowMgr->CloseByClass(WindowClass::dateInfoPanel);
        }
    }
}

#endif // TARGET_OS_OSX
