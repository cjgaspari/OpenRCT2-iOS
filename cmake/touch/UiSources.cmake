# OpenRCT2 Touch fork hook: platform sources for the openrct2 UI target.
# Sets OPENRCT2_UI_SWIFT_SOURCES and appends to OPENRCT2_UI_MM_SOURCES.

set(OPENRCT2_UI_SWIFT_SOURCES "")

# Shared chrome core (action vocabulary, router, park/browser snapshots,
# native panel bridges and prompts) for the iPhone/iPad and Mac Liquid Glass
# chrome.
if (OPENRCT2_IOS OR OPENRCT2_MACOS)
    list(APPEND OPENRCT2_UI_SOURCES
        "${ROOT_DIR}/shared/chrome-core/ChromeActionRouter.cpp"
        "${ROOT_DIR}/shared/chrome-core/ChromePanels.cpp"
        "${ROOT_DIR}/shared/chrome-core/ChromeOptions.cpp"
        "${ROOT_DIR}/shared/chrome-core/ChromeSnapshots.cpp"
        "${ROOT_DIR}/shared/chrome-core/ParkStateSnapshot.cpp")
endif ()
if (OPENRCT2_IOS)
    include("${ROOT_DIR}/ios/cmake/UiSources.cmake")
elseif (OPENRCT2_MACOS AND EXISTS "${ROOT_DIR}/macos/cmake/UiSources.cmake")
    include("${ROOT_DIR}/macos/cmake/UiSources.cmake")
endif ()
