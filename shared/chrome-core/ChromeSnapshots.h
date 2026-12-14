/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#pragma once

#include <cstdint>
#include <openrct2/core/StringTypes.h>
#include <string>
#include <vector>

namespace OpenRCT2::Ui::Chrome
{
    // One selectable scenario row, kept by the platform to start or preview it.
    struct ScenarioPickerEntry
    {
        int32_t id{};
        std::string path;
        std::string internalName;
        bool locked{};
    };

    /**
     * JSON for the native scenario picker: sources, scenarios (with objective,
     * category, lock state and high score) and the selected source. Decoded by
     * the Swift ScenarioPickerModel. Fills outEntries with the rows it listed.
     */
    std::string BuildScenarioPickerSnapshotJSON(std::vector<ScenarioPickerEntry>& outEntries);

    struct LoadSaveSnapshotRequest
    {
        u8string directory;
        u8string filterPattern; // ";"-separated, e.g. "*.park;*.sv6"
        bool isSave{};
        u8string defaultName;
    };

    /**
     * JSON for the native load/save browser: title, default name, empty text
     * and the files (name, date and size detail, loaded flag), newest first by
     * the upstream file-browser sort. Fills outPaths in row order.
     */
    std::string BuildLoadSaveSnapshotJSON(const LoadSaveSnapshotRequest& request, std::vector<u8string>& outPaths);

    // The current park's file name without extension, or "park".
    u8string DefaultParkSaveName();
} // namespace OpenRCT2::Ui::Chrome
