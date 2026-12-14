/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#include "ChromeSnapshots.h"

#include <algorithm>
#include <cstddef>
#include <cstdio>
#include <iterator>
#include <openrct2-ui/UiStringIds.h>
#include <openrct2-ui/interface/FileBrowser.h>
#include <openrct2-ui/interface/Objective.h>
#include <openrct2/Game.h>
#include <openrct2/OpenRCT2.h>
#include <openrct2/config/Config.h>
#include <openrct2/core/EnumUtils.hpp>
#include <openrct2/core/FileScanner.h>
#include <openrct2/core/Json.hpp>
#include <openrct2/core/Path.hpp>
#include <openrct2/core/String.hpp>
#include <openrct2/localisation/Formatter.h>
#include <openrct2/localisation/Formatting.h>
#include <openrct2/localisation/StringIds.h>
#include <openrct2/platform/Platform.h>
#include <openrct2/rct12/RCT12.h>
#include <openrct2/scenario/Scenario.h>
#include <openrct2/scenario/ScenarioCategory.h>
#include <openrct2/scenario/ScenarioObjective.h>
#include <openrct2/scenario/ScenarioRepository.h>
#include <openrct2/scenario/ScenarioSources.h>
#include <optional>
#include <utility>

namespace OpenRCT2::Ui::Chrome
{
    namespace
    {
        constexpr int32_t kInitialNumUnlockedScenarios = 5;
        constexpr int32_t kSourceCount = 10;

        constexpr StringId kScenarioOriginStringIds[] = {
            STR_SCENARIO_CATEGORY_RCT1,
            STR_SCENARIO_CATEGORY_RCT1_AA,
            STR_SCENARIO_CATEGORY_RCT1_LL,
            STR_SCENARIO_CATEGORY_RCT2,
            STR_SCENARIO_CATEGORY_RCT2_WW,
            STR_SCENARIO_CATEGORY_RCT2_TT,
            STR_SCENARIO_CATEGORY_UCES,
            STR_SCENARIO_CATEGORY_REAL_PARKS,
            STR_SCENARIO_CATEGORY_EXTRAS_PARKS,
            STR_SCENARIO_CATEGORY_OTHER_PARKS,
        };

        constexpr uint64_t kKibiByte = 1024;
        constexpr uint64_t kMebiByte = kKibiByte * 1024;

        struct ScenarioRow
        {
            int32_t id{};
            const ScenarioIndexEntry* scenario{};
            bool locked{};
        };

        std::string PlainText(std::string_view text)
        {
            return RCT12RemoveFormattingUTF8(text);
        }

        std::string StringFromId(StringId stringId)
        {
            return PlainText(FormatStringIDLegacy(stringId, nullptr));
        }

        std::string ObjectiveText(const ScenarioIndexEntry& scenario)
        {
            const auto objectiveIndex = EnumValue(scenario.ObjectiveType);
            if (objectiveIndex >= std::size(kObjectiveNames))
            {
                return {};
            }

            Scenario::Objective objective = {
                .Type = scenario.ObjectiveType,
                .Year = scenario.ObjectiveArg1,
                .NumGuests = static_cast<uint16_t>(scenario.ObjectiveArg3),
                .Currency = scenario.ObjectiveArg2,
            };
            Formatter ft;
            formatObjective(ft, objective);
            return PlainText(FormatStringIDLegacy(kObjectiveNames[objectiveIndex], ft.Data()));
        }

        std::string CompanyValueText(money64 companyValue)
        {
            Formatter ft;
            ft.Add<money64>(companyValue);
            return PlainText(FormatStringIDLegacy(STR_CURRENCY_FORMAT, ft.Data()));
        }

        std::vector<ScenarioRow> BuildRowsForSource(int32_t sourceID)
        {
            std::vector<ScenarioRow> rows;
            const bool lockingEnabled = Config::Get().general.scenarioUnlockingEnabled && sourceID < 6;
            int32_t numUnlocks = kInitialNumUnlockedScenarios;
            uint32_t rct1CompletedScenarios = 0;
            std::optional<size_t> megaParkIndex;

            const auto scenarioCount = ScenarioRepositoryGetCount();
            for (size_t index = 0; index < scenarioCount; ++index)
            {
                const auto* scenario = ScenarioRepositoryGetByIndex(index);
                if (scenario == nullptr || EnumValue(scenario->SourceGame) != sourceID)
                {
                    continue;
                }

                bool locked = false;
                if (lockingEnabled)
                {
                    locked = numUnlocks <= 0;
                    if (scenario->Highscore == nullptr)
                    {
                        --numUnlocks;
                    }
                    else if (scenario->ScenarioId < SC_MEGA_PARK)
                    {
                        rct1CompletedScenarios |= 1u << scenario->ScenarioId;
                    }

                    if (scenario->ScenarioId == SC_MEGA_PARK)
                    {
                        megaParkIndex = rows.size();
                    }
                }

                rows.push_back({ static_cast<int32_t>(index), scenario, locked });
            }

            if (megaParkIndex.has_value() && megaParkIndex.value() < rows.size())
            {
                const uint32_t required = (1u << SC_MEGA_PARK) - 1u;
                const bool megaParkLocked = (rct1CompletedScenarios & required) != required;
                rows[megaParkIndex.value()].locked = megaParkLocked;
                if (megaParkLocked && Config::Get().general.scenarioHideMegaPark)
                {
                    rows.erase(rows.begin() + static_cast<std::ptrdiff_t>(megaParkIndex.value()));
                }
            }

            return rows;
        }

        json_t ScenarioJSON(const ScenarioRow& row)
        {
            const auto& scenario = *row.scenario;
            json_t result = {
                { "id", row.id },
                { "sourceID", EnumValue(scenario.SourceGame) },
                { "categoryID", EnumValue(scenario.Category) },
                { "categoryTitle", StringFromId(Scenario::kScenarioCategoryStringIds[EnumValue(scenario.Category)]) },
                { "title", scenario.Name },
                { "details", scenario.Details },
                { "objective", ObjectiveText(scenario) },
                { "isLocked", row.locked },
            };

            if (scenario.Highscore != nullptr)
            {
                result["completedBy"] = scenario.Highscore->name.empty() ? "???" : scenario.Highscore->name;
                result["companyValue"] = CompanyValueText(scenario.Highscore->company_value);
            }
            else
            {
                result["completedBy"] = nullptr;
                result["companyValue"] = nullptr;
            }

            if (Config::Get().general.debuggingTools)
            {
                result["debugPath"] = scenario.Path;
            }
            else
            {
                result["debugPath"] = nullptr;
            }
            return result;
        }

        std::string HumanFileSize(uint64_t bytes)
        {
            char buffer[32];
            if (bytes >= kMebiByte)
            {
                std::snprintf(buffer, sizeof(buffer), "%.1f MB", static_cast<double>(bytes) / kMebiByte);
            }
            else if (bytes >= kKibiByte)
            {
                std::snprintf(buffer, sizeof(buffer), "%llu KB", static_cast<unsigned long long>(bytes / kKibiByte));
            }
            else
            {
                std::snprintf(buffer, sizeof(buffer), "%llu B", static_cast<unsigned long long>(bytes));
            }
            return buffer;
        }

        std::vector<FileBrowser::LoadSaveListItem> ScanFiles(const u8string& directory, std::string_view extensionPattern)
        {
            using namespace OpenRCT2::Ui::FileBrowser;
            std::vector<LoadSaveListItem> items;
            for (const u8string_view extToken : String::split(extensionPattern, ";"))
            {
                const u8string filter = Path::Combine(directory, extToken);
                auto scanner = Path::scanDirectory(filter, false);
                while (scanner->next())
                {
                    LoadSaveListItem item;
                    item.path = scanner->getPath();
                    item.type = FileType::file;
                    item.dateModified = Platform::FileGetModifiedTime(item.path.c_str());
                    item.dateFormatted = Platform::FormatShortDate(item.dateModified);
                    item.fileSizeBytes = Platform::GetFileSize(item.path.c_str());
                    item.loaded = item.path == gCurrentLoadedPath;
                    item.name = Path::GetFileNameWithoutExtension(item.path);
                    items.push_back(std::move(item));
                }
            }
            std::sort(items.begin(), items.end(), ListItemSort);
            return items;
        }
    } // namespace

    std::string BuildScenarioPickerSnapshotJSON(std::vector<ScenarioPickerEntry>& outEntries)
    {
        json_t sources = json_t::array();
        json_t scenarios = json_t::array();
        outEntries.clear();

        int32_t firstSource = -1;
        for (int32_t sourceID = 0; sourceID < kSourceCount; ++sourceID)
        {
            auto rows = BuildRowsForSource(sourceID);
            if (rows.empty())
            {
                continue;
            }

            if (firstSource < 0)
            {
                firstSource = sourceID;
            }
            const auto sourceTitle = StringFromId(kScenarioOriginStringIds[sourceID]);
            sources.push_back({
                { "id", sourceID },
                { "title", sourceTitle },
                { "shortTitle", sourceTitle },
                { "scenarioCount", rows.size() },
                { "showsCategories", sourceID != EnumValue(ScenarioSource::real) },
            });

            for (const auto& row : rows)
            {
                scenarios.push_back(ScenarioJSON(row));
                outEntries.push_back({ row.id, row.scenario->Path, row.scenario->InternalName, row.locked });
            }
        }

        int32_t selectedSource = Config::Get().interface.scenarioSelectLastTab;
        const bool selectedSourceExists = std::any_of(sources.begin(), sources.end(), [selectedSource](const auto& source) {
            return source.at("id").template get<int32_t>() == selectedSource;
        });
        if (!selectedSourceExists)
        {
            selectedSource = firstSource;
        }

        json_t snapshot = {
            { "title", StringFromId(STR_SELECT_SCENARIO) },
            { "lockedTitle", StringFromId(STR_SCENARIO_LOCKED) },
            { "lockedMessage", StringFromId(STR_SCENARIO_LOCKED_DESC) },
            { "selectedSourceID", selectedSource },
            { "sources", std::move(sources) },
            { "scenarios", std::move(scenarios) },
        };
        return snapshot.dump();
    }

    std::string BuildLoadSaveSnapshotJSON(const LoadSaveSnapshotRequest& request, std::vector<u8string>& outPaths)
    {
        outPaths.clear();
        json_t files = json_t::array();

        const auto items = ScanFiles(request.directory, request.filterPattern);
        int32_t index = 0;
        for (const auto& item : items)
        {
            std::string detail = item.dateFormatted;
            if (!detail.empty())
            {
                detail += "  ·  ";
            }
            detail += HumanFileSize(item.fileSizeBytes);

            files.push_back({
                { "id", index },
                { "name", item.name },
                { "detail", detail },
                { "isLoaded", item.loaded },
            });
            outPaths.push_back(item.path);
            ++index;
        }

        json_t snapshot = {
            { "isSave", request.isSave },
            { "title", request.isSave ? "Save Park" : "Load Park" },
            { "defaultName", request.defaultName },
            { "emptyMessage",
              request.isSave ? "No saved parks yet. Name your park below and tap Save." : "No saved parks were found." },
            { "files", std::move(files) },
        };
        return snapshot.dump();
    }

    u8string DefaultParkSaveName()
    {
        if (!gScenarioSavePath.empty())
        {
            auto name = Path::GetFileNameWithoutExtension(gScenarioSavePath);
            if (!name.empty())
            {
                return name;
            }
        }
        return u8"park";
    }
} // namespace OpenRCT2::Ui::Chrome
