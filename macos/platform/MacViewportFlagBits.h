/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

#pragma once

// Raw viewport flag bits for the Mac Liquid Glass bridges.
//
// Upstream 0.5.8 replaced the VIEWPORT_FLAG_* bitmask with
// FlagHolder<uint32_t, ViewportFlag>. The bit positions are unchanged (upstream
// keeps them stable for plugins), so the Mac chrome keeps working on raw bits
// via Viewport::flags.holder and these named masks.

#include <cstdint>
#include <openrct2/core/EnumUtils.hpp>
#include <openrct2/interface/ViewportFlags.h>

namespace OpenRCT2
{
    namespace MacViewportBits
    {
        constexpr uint32_t Bit(ViewportFlag flag)
        {
            return static_cast<uint32_t>(EnumToFlag(flag));
        }
    } // namespace MacViewportBits

    constexpr uint32_t VIEWPORT_FLAG_GRIDLINES = MacViewportBits::Bit(ViewportFlag::gridlines);
    constexpr uint32_t VIEWPORT_FLAG_UNDERGROUND_INSIDE = MacViewportBits::Bit(ViewportFlag::undergroundInside);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_BASE = MacViewportBits::Bit(ViewportFlag::hideBase);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_VERTICAL = MacViewportBits::Bit(ViewportFlag::hideVertical);
    constexpr uint32_t VIEWPORT_FLAG_SOUND_ON = MacViewportBits::Bit(ViewportFlag::soundOn);
    constexpr uint32_t VIEWPORT_FLAG_LAND_OWNERSHIP = MacViewportBits::Bit(ViewportFlag::landOwnership);
    constexpr uint32_t VIEWPORT_FLAG_CONSTRUCTION_RIGHTS = MacViewportBits::Bit(ViewportFlag::constructionRights);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_ENTITIES = MacViewportBits::Bit(ViewportFlag::hideEntities);
    constexpr uint32_t VIEWPORT_FLAG_CLIP_VIEW = MacViewportBits::Bit(ViewportFlag::clipView);
    constexpr uint32_t VIEWPORT_FLAG_CLIP_VIEW_SEE_THROUGH = MacViewportBits::Bit(ViewportFlag::clipViewSeeThrough);
    constexpr uint32_t VIEWPORT_FLAG_HIGHLIGHT_PATH_ISSUES = MacViewportBits::Bit(ViewportFlag::highlightPathIssues);
    constexpr uint32_t VIEWPORT_FLAG_TRANSPARENT_BACKGROUND = MacViewportBits::Bit(ViewportFlag::transparentBackground);
    constexpr uint32_t VIEWPORT_FLAG_LAND_HEIGHTS = MacViewportBits::Bit(ViewportFlag::landHeights);
    constexpr uint32_t VIEWPORT_FLAG_TRACK_HEIGHTS = MacViewportBits::Bit(ViewportFlag::trackHeights);
    constexpr uint32_t VIEWPORT_FLAG_PATH_HEIGHTS = MacViewportBits::Bit(ViewportFlag::pathHeights);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_RIDES = MacViewportBits::Bit(ViewportFlag::hideRides);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_VEHICLES = MacViewportBits::Bit(ViewportFlag::hideVehicles);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_VEGETATION = MacViewportBits::Bit(ViewportFlag::hideVegetation);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_SCENERY = MacViewportBits::Bit(ViewportFlag::hideScenery);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_PATHS = MacViewportBits::Bit(ViewportFlag::hidePaths);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_SUPPORTS = MacViewportBits::Bit(ViewportFlag::hideSupports);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_GUESTS = MacViewportBits::Bit(ViewportFlag::hideGuests);
    constexpr uint32_t VIEWPORT_FLAG_HIDE_STAFF = MacViewportBits::Bit(ViewportFlag::hideStaff);
    constexpr uint32_t VIEWPORT_FLAG_INVISIBLE_RIDES = MacViewportBits::Bit(ViewportFlag::invisibleRides);
    constexpr uint32_t VIEWPORT_FLAG_INVISIBLE_VEHICLES = MacViewportBits::Bit(ViewportFlag::invisibleVehicles);
    constexpr uint32_t VIEWPORT_FLAG_INVISIBLE_VEGETATION = MacViewportBits::Bit(ViewportFlag::invisibleVegetation);
    constexpr uint32_t VIEWPORT_FLAG_INVISIBLE_SCENERY = MacViewportBits::Bit(ViewportFlag::invisibleScenery);
    constexpr uint32_t VIEWPORT_FLAG_INVISIBLE_PATHS = MacViewportBits::Bit(ViewportFlag::invisiblePaths);
    constexpr uint32_t VIEWPORT_FLAG_INVISIBLE_SUPPORTS = MacViewportBits::Bit(ViewportFlag::invisibleSupports);
    constexpr uint32_t VIEWPORT_FLAG_INDEPENDENT_ROTATION = MacViewportBits::Bit(ViewportFlag::independentRotation);
    constexpr uint32_t VIEWPORT_FLAG_RENDERING_INHIBITED = MacViewportBits::Bit(ViewportFlag::renderingInhibited);
} // namespace OpenRCT2
