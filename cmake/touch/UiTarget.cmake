# OpenRCT2 Touch fork hook: platform settings for the openrct2 UI target,
# applied right after the target is created.

if (OPENRCT2_IOS OR OPENRCT2_MACOS)
    target_include_directories(openrct2 PRIVATE "${ROOT_DIR}/shared")
endif ()

if (OPENRCT2_IOS)
    include("${ROOT_DIR}/ios/cmake/UiTarget.cmake")
elseif (OPENRCT2_MACOS AND EXISTS "${ROOT_DIR}/macos/cmake/UiTarget.cmake")
    include("${ROOT_DIR}/macos/cmake/UiTarget.cmake")
endif ()
