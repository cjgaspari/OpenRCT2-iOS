# OpenRCT2 Mac Liquid Glass sources for the openrct2 UI target.
# Included from cmake/touch/UiSources.cmake; keep fork sources here, not in
# upstream's src/openrct2-ui/CMakeLists.txt.

# Native AppKit/SwiftUI host (not Catalyst, not iOS Touch reuse).
list(APPEND OPENRCT2_UI_MM_SOURCES
    "${ROOT_DIR}/macos/platform/MacCocoaWindow.mm"
    "${ROOT_DIR}/macos/platform/MacNativeChrome.mm"
    "${ROOT_DIR}/macos/platform/MacNativeUI.mm")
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
    "${ROOT_DIR}/macos/platform/chrome/MacGlassChrome.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacGlassToast.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacToolbarMenus.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacMenuBar.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacNativeAlerts.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacPanelPresenter.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacGlassPanelStyle.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacGlassStyleLab.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacUILab.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacTitleChrome.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacTitleBrowsers.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacParkChromeHost.swift"
    "${ROOT_DIR}/macos/platform/chrome/MacParkChromeBridges.swift")
