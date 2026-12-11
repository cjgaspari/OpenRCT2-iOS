# OpenRCT2 Mac Liquid Glass settings for the openrct2 UI executable. SDL and
# libopenrct2 are linked by upstream's generic macOS branch.

set_target_properties(openrct2 PROPERTIES
    Swift_MODULE_NAME OpenRCT2MacChrome)
set_source_files_properties(${OPENRCT2_UI_SWIFT_SOURCES} PROPERTIES
    COMPILE_OPTIONS "-parse-as-library")
target_include_directories(openrct2 PRIVATE "${ROOT_DIR}/macos/platform")
target_link_libraries(openrct2
    "-framework SwiftUI"
    "-framework Combine"
    "-framework AppKit")
