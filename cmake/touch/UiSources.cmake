# OpenRCT2 Touch fork hook: platform sources for the openrct2 UI target.
# Sets OPENRCT2_UI_SWIFT_SOURCES and appends to OPENRCT2_UI_MM_SOURCES.

set(OPENRCT2_UI_SWIFT_SOURCES "")
if (OPENRCT2_IOS)
    include("${ROOT_DIR}/ios/cmake/UiSources.cmake")
elseif (OPENRCT2_MACOS AND EXISTS "${ROOT_DIR}/macos/cmake/UiSources.cmake")
    include("${ROOT_DIR}/macos/cmake/UiSources.cmake")
endif ()
