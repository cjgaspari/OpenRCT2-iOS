# OpenRCT2 Touch iPhone/iPad sources for the openrct2-ui target.
# Included from cmake/touch/UiSources.cmake; keep fork sources here, not in
# upstream's src/openrct2-ui/CMakeLists.txt.

list(APPEND OPENRCT2_UI_MM_SOURCES
    "${ROOT_DIR}/ios/platform/UiContext.iOS.mm"
    "${ROOT_DIR}/ios/platform/IOSUIKitWindow.iOS.mm"
    "${ROOT_DIR}/ios/platform/NativeChrome.iOS.mm"
    "${ROOT_DIR}/ios/platform/NativeChromeOverlay.iOS.mm"
    "${ROOT_DIR}/ios/platform/NativeChromeModals.iOS.mm"
    "${ROOT_DIR}/ios/platform/NativeScenarioPicker.iOS.mm"
    "${ROOT_DIR}/ios/platform/NativeLoadSave.iOS.mm")
# Shared ChromeKit sources are listed in both the iOS and Mac UI targets.
set(OPENRCT2_UI_SWIFT_SOURCES
    "${ROOT_DIR}/shared/ChromeKit/ChromeAction.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeMenuCatalog.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeMenuViews.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeGlassTokens.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeGlassControls.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeToolbarGroup.swift"
    "${ROOT_DIR}/shared/ChromeKit/DesktopChromeItems.swift"
    "${ROOT_DIR}/shared/ChromeKit/DesktopChromeViews.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeStatusPill.swift"
    "${ROOT_DIR}/shared/ChromeKit/ParkChromeModel.swift"
    "${ROOT_DIR}/shared/ChromeKit/ScenarioPickerModel.swift"
    "${ROOT_DIR}/shared/ChromeKit/LoadSaveModel.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeBrowserStyle.swift"
    "${ROOT_DIR}/shared/ChromeKit/ScenarioPickerBrowser.swift"
    "${ROOT_DIR}/shared/ChromeKit/LoadSaveBrowser.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromePanelBridges.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromePanelStyle.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeSettingsPanels.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeInfoPanels.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeInterfacePrefs.swift"
    "${ROOT_DIR}/shared/ChromeKit/ChromeLabPanels.swift"
    "${ROOT_DIR}/ios/platform/chrome/GlassChrome.swift"
    "${ROOT_DIR}/ios/platform/chrome/ParkChromeRootView.swift"
    "${ROOT_DIR}/ios/platform/chrome/ParkChromePanels.swift"
    "${ROOT_DIR}/ios/platform/chrome/DesktopParkChrome.swift"
    "${ROOT_DIR}/ios/platform/chrome/RCT2ImportView.swift"
    "${ROOT_DIR}/ios/platform/chrome/ChromeRegionPlacement.swift"
    "${ROOT_DIR}/ios/platform/chrome/ParkChromeViews.swift"
    "${ROOT_DIR}/ios/platform/chrome/ParkChromeLayout.swift"
    "${ROOT_DIR}/ios/platform/chrome/ParkChromeHost.swift"
    "${ROOT_DIR}/ios/platform/chrome/ParkChromeBridges.swift")
