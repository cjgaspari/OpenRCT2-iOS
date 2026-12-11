# OpenRCT2 Touch iPhone/iPad settings for the openrct2 UI target. On iOS the
# UI is a static library (libopenrct2-ui.a) that the openrct2-touch app links,
# because SDL's UIKit bootstrap owns the process and calls SDL_main.

set_target_properties(openrct2 PROPERTIES
    OUTPUT_NAME openrct2-ui
    Swift_MODULE_NAME OpenRCT2TouchChrome)
# Chrome Swift lives in this static library. Without -parse-as-library,
# swiftc emits a stub `main` that returns 0; linking it replaces SDL2main
# and the process exits after +load, before UIKit/SDL start.
set_source_files_properties(${OPENRCT2_UI_SWIFT_SOURCES} PROPERTIES
    COMPILE_OPTIONS "-parse-as-library")
target_include_directories(openrct2 PRIVATE "${ROOT_DIR}/ios/platform")

if (TARGET SDL2::SDL2-static)
    set(OPENRCT2_SDL_TARGET SDL2::SDL2-static)
elseif (TARGET SDL2::SDL2)
    set(OPENRCT2_SDL_TARGET SDL2::SDL2)
else ()
    message(FATAL_ERROR "SDL2 did not provide a linkable CMake target")
endif ()
target_link_libraries(openrct2 "libopenrct2" ${OPENRCT2_SDL_TARGET})
target_link_libraries(openrct2
    "-framework SwiftUI"
    "-framework Combine")

# Simulator builds keep the chrome/import diagnostics that
# scripts/run-ios-sim.sh verify reads as presentation proof. Device and
# TestFlight builds stay quiet (see ios/platform/TouchLogging.iOS.h).
if (OPENRCT2_IOS_PLATFORM STREQUAL "SIMULATOR")
    target_compile_definitions(openrct2 PRIVATE OPENRCT2_TOUCH_VERBOSE_LOG=1)
endif ()
