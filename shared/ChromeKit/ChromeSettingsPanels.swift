/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Shared settings panels (one implementation for Mac and iPhone/iPad):
 * Options, Cheats, Themes, Custom Currency, Debug Paint, Transparency,
 * View Clipping, Asset Packs and the Shortcut Keys list. Moved from the Mac
 * MacOptionsCheats.swift / MacDensePanels.swift.
 *****************************************************************************/

import SwiftUI

/// Options config bool keys; must match ConfigBoolPtr in ChromePanels.cpp.
enum ChromeConfigKey: Int32 {
    case uncapFPS = 0
    case useVSync = 1
    case showFPS = 2
    case landscapeSmoothing = 3
    case alwaysShowGridlines = 4
    case dayNightCycle = 5
    case enableLightFx = 6
    case renderWeatherEffects = 7
    case renderWeatherGloom = 8
    case transparentWater = 9
    case showGuestPurchases = 10
    case edgeScrolling = 11
    case invertViewportDrag = 12
    case zoomToCursor = 13
    case trapCursor = 14
    case toolbarShowFinances = 15
    case toolbarShowResearch = 16
    case toolbarShowCheats = 17
    case toolbarShowNews = 18
    case toolbarShowMute = 19
    case toolbarShowChat = 20
    case toolbarShowZoom = 21
    case masterSoundEnabled = 22
    case soundEnabled = 23
    case rideMusicEnabled = 24
    case audioFocus = 25
    case debuggingTools = 26
    case autoStaffPlacement = 27
    case autoOpenShops = 28
    case showRealNamesOfGuests = 29
    case showRealNamesOfStaff = 30
    case confirmationPrompt = 31
    case allowEarlyCompletion = 32
    case toolbarShowRotateAnticlockwise = 33
}

/// CheatType raw values; must match Cheats.h.
enum ChromeCheatType: Int32, CaseIterable {
    case sandboxMode = 0
    case disableClearanceChecks = 1
    case disableSupportLimits = 2
    case showAllOperatingModes = 3
    case showVehiclesFromOtherTrackTypes = 4
    case disableTrainLengthLimit = 5
    case enableChainLiftOnAllTrack = 6
    case disableBrakesFailure = 8
    case disableAllBreakdowns = 9
    case buildInPauseMode = 11
    case ignoreRideIntensity = 12
    case disableVandalism = 13
    case disableLittering = 14
    case noMoney = 15
    case freezeWeather = 36
    case neverendingMarketing = 40
    case allowArbitraryRideTypeChanges = 41
    case disableRideValueAging = 43
    case ignoreResearchStatus = 44
    case enableAllDrawableTrackPieces = 45
    case allowTrackPlaceInvalidHeights = 48
    case allowRegularPathAsQueue = 50
    case allowSpecialColourSchemes = 51
    case ignorePrice = 53
    case disableGrassGrowing = 54
    case disablePlantAging = 25
    case makeDestructible = 30 // CheatsState.makeAllDestructible via makeDestructible
}

// MARK: - Options

/// Options setting keys; must match OptionKey in ChromeOptions.cpp. Grouped
/// as the classic Options tabs.
enum ChromeOptionKey: Int32 {
    // Display
    case fullscreenMode = 100
    case resolution = 101
    case windowScale = 102
    case drawingEngine = 103
    case frameRateLimit = 104
    case showFPS = 105
    case multithreading = 106
    case minimiseFocusLoss = 107
    case disableScreensaver = 108
    // Rendering
    case landscapeSmoothing = 110
    case gridlines = 111
    case upperCaseBanners = 112
    case showGuestPurchases = 113
    case transparentScreenshot = 114
    case virtualFloor = 115
    case dayNightCycle = 116
    case lightFx = 117
    case lightFxVehicles = 118
    case weatherEffects = 119
    case disableLightning = 120
    // Culture
    case language = 130
    case currency = 131
    case distance = 132
    case temperature = 133
    case heightLabels = 134
    case dateFormat = 135
    // Audio
    case audioDevice = 140
    case masterSound = 141
    case masterVolume = 142
    case soundEffects = 143
    case soundVolume = 144
    case rideMusic = 145
    case rideMusicVolume = 146
    case audioFocus = 147
    case titleMusic = 148
    // Interface
    case theme = 150
    case toolbarButtonsCentred = 151
    // Controls
    case edgeScrolling = 160
    case trapCursor = 161
    case invertDrag = 162
    case zoomToCursor = 163
    case windowButtonsOnLeft = 164
    case enlargedUi = 165
    case touchEnhancements = 166
    case gamepadDeadzone = 167
    case gamepadSensitivity = 168
    // Misc
    case titleSequence = 170
    case scenarioPreviews = 171
    case scenarioUnlocking = 172
    case allowEarlyCompletion = 173
    case realNamesGuests = 174
    case realNamesStaff = 175
    case autoStaffPlacement = 176
    case autoOpenShops = 177
    case inspectionInterval = 178
    // Advanced
    case rct1Path = 180
    case savePluginData = 181
    case nativeLoadSave = 182
    case autosaveFrequency = 183
    case autosaveAmount = 184
    case debuggingTools = 185
    case stayConnected = 186
    case rct1PathBrowse = 187
    case rct1PathClear = 188
}

/// Windows the classic Options / About windows open; must match
/// OpenRCT2ChromeOpenRelatedWindow in ChromeOptions.cpp.
enum ChromeRelatedWindow: Int32 {
    case themes = 0
    case customCurrency = 1
    case assetPacks = 2
    case shortcutKeys = 3
    case changelog = 4
    case contributors = 5

    func open() {
        OpenRCT2ChromeOpenRelatedWindow(rawValue)
    }
}

/// Redraw trigger: bumped after every change because one setting can enable,
/// disable or rename another (language, light FX, enlarged UI, ...).
@MainActor
@Observable
final class ChromeOptionsModel {
    var revision = 0

    func changed() {
        revision += 1
        NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
    }
}

/// The classic Options window's tabs and groups, with the same settings.
/// Platform-specific settings are hidden by the C++ (OpenRCT2ChromeOptionVisible).
struct ChromeOptionsPanel: View {
    @State private var model = ChromeOptionsModel()

    static let tabs = ["Display", "Rendering", "Culture", "Audio", "Interface", "Controls", "Misc", "Advanced"]

    var body: some View {
        ChromePanelGroupedTabs(tabs: Self.tabs) { tab in
            ChromeOptionsPage(tab: tab, model: model)
        }
    }
}

private struct ChromeOptionsPage: View {
    let tab: String
    let model: ChromeOptionsModel

    var body: some View {
        // Read so every change redraws the page.
        let _ = model.revision
        switch tab {
        case "Display": display
        case "Rendering": rendering
        case "Culture": culture
        case "Audio": audio
        case "Interface": interface
        case "Controls": controls
        case "Misc": misc
        default: advanced
        }
    }

    // MARK: Tabs

    @ViewBuilder
    private var display: some View {
        Section("Window") {
            picker("Fullscreen mode", .fullscreenMode)
            picker("Resolution", .resolution)
            stepper("UI scale", .windowScale, step: 25, minimum: 50, suffix: "%")
        }
        Section("Rendering") {
            picker("Drawing engine", .drawingEngine)
            picker("Frame rate limit", .frameRateLimit)
            toggle("Show FPS", .showFPS)
            toggle("Multithreading", .multithreading)
        }
        Section("Behaviour") {
            toggle("Minimise fullscreen on focus loss", .minimiseFocusLoss)
            toggle("Disable screensaver and screen lock", .disableScreensaver)
        }
    }

    @ViewBuilder
    private var rendering: some View {
        Section("Rendering") {
            toggle("Landscape smoothing", .landscapeSmoothing)
            toggle("Show gridlines", .gridlines)
            toggle("Upper-case banners and signs", .upperCaseBanners)
            toggle("Show guest purchases", .showGuestPurchases)
            toggle("Transparent screenshots", .transparentScreenshot)
            picker("Virtual floor style", .virtualFloor)
            configToggle("Transparent water", .transparentWater)
        }
        Section("Effects") {
            toggle("Cycle day-night", .dayNightCycle)
            toggle("Lighting effects", .lightFx)
            toggle("Lighting effects for vehicles", .lightFxVehicles)
            toggle("Render weather effects", .weatherEffects)
            configToggle("Weather gloom", .renderWeatherGloom)
            toggle("Disable lightning effect", .disableLightning)
        }
    }

    @ViewBuilder
    private var culture: some View {
        Section {
            picker("Language", .language)
            picker("Currency", .currency)
            related("Custom currency…", .customCurrency)
            picker("Distance and speed", .distance)
            picker("Temperature", .temperature)
            picker("Height labels", .heightLabels)
            picker("Date format", .dateFormat)
        }
    }

    @ViewBuilder
    private var audio: some View {
        Section {
            picker("Audio device", .audioDevice)
            toggle("Master volume", .masterSound)
            slider("Master volume level", .masterVolume)
            toggle("Sound effects", .soundEffects)
            slider("Sound effects volume", .soundVolume)
            toggle("Ride music", .rideMusic)
            slider("Ride music volume", .rideMusicVolume)
            toggle("Mute audio when the window loses focus", .audioFocus)
            picker("Title screen music", .titleMusic)
        }
    }

    @ViewBuilder
    private var interface: some View {
        Section("Themes") {
            picker("Current theme", .theme)
            related("Edit themes…", .themes)
        }
        if visible(.toolbarButtonsCentred) {
            Section("Toolbar") {
                toggle("Centre toolbar buttons", .toolbarButtonsCentred)
            }
        }
        // Platform rows (the Mac glass HUD and its toolbar buttons).
        ChromePanels.presenter?.optionsInterfaceRows()
    }

    @ViewBuilder
    private var controls: some View {
        Section("Controls") {
            toggle("Edge scrolling", .edgeScrolling)
            toggle("Trap mouse cursor in window", .trapCursor)
            toggle("Invert right mouse drag", .invertDrag)
            toggle("Zoom to cursor", .zoomToCursor)
            toggle("Window buttons on the left", .windowButtonsOnLeft)
            toggle("Enlarged UI", .enlargedUi)
            toggle("Touch enhancements", .touchEnhancements)
            related("Shortcut keys…", .shortcutKeys)
        }
        Section("Gamepad") {
            slider("Deadzone", .gamepadDeadzone)
            slider("Sensitivity", .gamepadSensitivity)
        }
    }

    @ViewBuilder
    private var misc: some View {
        Section("Title sequence") {
            picker("Title sequence", .titleSequence)
        }
        Section("Scenario options") {
            picker("Scenario previews", .scenarioPreviews)
            toggle("Unlock scenarios progressively", .scenarioUnlocking)
            toggle("Allow early scenario completion", .allowEarlyCompletion)
        }
        Section("Tweaks") {
            toggle("Show real names of guests", .realNamesGuests)
            toggle("Show real names of staff", .realNamesStaff)
            toggle("Auto staff placement", .autoStaffPlacement)
            toggle("Automatically open shops and stalls", .autoOpenShops)
            picker("Default inspection interval", .inspectionInterval)
            configToggle("Confirmation prompt", .confirmationPrompt)
        }
    }

    @ViewBuilder
    private var advanced: some View {
        if visible(.rct1Path) {
            Section("RollerCoaster Tycoon 1") {
                let path = chromeReadString(capacity: 1024) { OpenRCT2ChromeOptionGetText(ChromeOptionKey.rct1Path.rawValue, $0, $1) }
                LabeledContent("Path to RCT1") {
                    Text(path.isEmpty ? "Not set" : path)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(.secondary)
                        .help(path)
                }
                HStack {
                    action("Browse…", .rct1PathBrowse)
                    action("Clear", .rct1PathClear)
                }
            }
        }
        Section("Saving") {
            toggle("Export plug-in objects with saved games", .savePluginData)
            toggle("Use native load/save window", .nativeLoadSave)
            picker("Autosave frequency", .autosaveFrequency)
            stepper("Autosaves to keep", .autosaveAmount, step: 1, minimum: 1, suffix: "")
        }
        Section("Advanced") {
            toggle("Enable debugging tools", .debuggingTools)
            toggle("Stay connected after desync", .stayConnected)
            related("Asset packs…", .assetPacks)
        }
    }

    // MARK: Rows

    private func visible(_ key: ChromeOptionKey) -> Bool {
        OpenRCT2ChromeOptionVisible(key.rawValue)
    }

    private func set(_ key: ChromeOptionKey, _ value: Int32) {
        OpenRCT2ChromeOptionSet(key.rawValue, value)
        model.changed()
    }

    @ViewBuilder
    private func toggle(_ title: String, _ key: ChromeOptionKey) -> some View {
        if visible(key) {
            Toggle(title, isOn: Binding(
                get: { OpenRCT2ChromeOptionGet(key.rawValue) != 0 },
                set: { set(key, $0 ? 1 : 0) }
            ))
            .disabled(!OpenRCT2ChromeOptionEnabled(key.rawValue))
            .chromePanelControl()
        }
    }

    @ViewBuilder
    private func picker(_ title: String, _ key: ChromeOptionKey) -> some View {
        if visible(key) {
            let count = OpenRCT2ChromeOptionChoiceCount(key.rawValue)
            let names = (0..<max(count, 0)).map { index in
                chromeReadString { OpenRCT2ChromeOptionChoiceName(key.rawValue, index, $0, $1) }
            }
            Picker(title, selection: Binding(
                get: { OpenRCT2ChromeOptionGet(key.rawValue) },
                set: { set(key, $0) }
            )) {
                ForEach(names.indices, id: \.self) { index in
                    Text(names[index]).tag(Int32(index))
                }
            }
            .disabled(!OpenRCT2ChromeOptionEnabled(key.rawValue))
            .chromePanelControl()
        }
    }

    @ViewBuilder
    private func stepper(_ title: String, _ key: ChromeOptionKey, step: Int32, minimum: Int32, suffix: String) -> some View {
        if visible(key) {
            let value = OpenRCT2ChromeOptionGet(key.rawValue)
            Stepper {
                LabeledContent(title) {
                    Text("\(value)\(suffix)").monospacedDigit()
                }
            } onIncrement: {
                set(key, value + step)
            } onDecrement: {
                if value - step >= minimum {
                    set(key, value - step)
                }
            }
            .chromePanelControl()
        }
    }

    /// 0–100 slider; the config is saved once the drag ends, as the classic
    /// window saves its sliders on close.
    @ViewBuilder
    private func slider(_ title: String, _ key: ChromeOptionKey) -> some View {
        if visible(key) {
            LabeledContent(title) {
                Slider(
                    value: Binding(
                        get: { Double(OpenRCT2ChromeOptionGet(key.rawValue)) },
                        set: { set(key, Int32($0.rounded())) }
                    ),
                    in: 0...100,
                    onEditingChanged: { editing in
                        if !editing {
                            OpenRCT2ChromeConfigSave()
                        }
                    }
                )
            }
            .disabled(!OpenRCT2ChromeOptionEnabled(key.rawValue))
            .chromePanelControl()
        }
    }

    @ViewBuilder
    private func action(_ title: String, _ key: ChromeOptionKey) -> some View {
        if visible(key) {
            Button(title) { set(key, 1) }
                .disabled(!OpenRCT2ChromeOptionEnabled(key.rawValue))
                .chromePanelControl()
        }
    }

    private func related(_ title: String, _ window: ChromeRelatedWindow) -> some View {
        Button(title) {
            window.open()
            model.changed()
        }
        .chromePanelControl()
    }

    /// Native-only extras kept from the first Mac panel (not in classic Options).
    private func configToggle(_ title: String, _ key: ChromeConfigKey) -> some View {
        Toggle(title, isOn: Binding(
            get: { OpenRCT2ChromeConfigGetBool(key.rawValue) },
            set: { value in
                OpenRCT2ChromeConfigSetBool(key.rawValue, value)
                OpenRCT2ChromeConfigSave()
                model.changed()
            }
        ))
        .chromePanelControl()
    }
}

// MARK: - Cheats

struct ChromeCheatsPanel: View {
    /// Snapshot of every toggle, reloaded after each change because one cheat
    /// can flip another. Read in `body` so a reload redraws the rows without
    /// resetting the selected tab or the scroll position.
    @State private var states: [Int32: Bool] = [:]

    var body: some View {
        let states = states
        ChromePanelTabs(tabs: ["Money", "Park", "Rides", "Guests", "Weather"]) { tab in
            rows(for: tab, states: states)
        }
        .onAppear { reload() }
    }

    private func reload() {
        var next: [Int32: Bool] = [:]
        for type in ChromeCheatType.allCases {
            next[type.rawValue] = OpenRCT2ChromeCheatGet(type.rawValue)
        }
        states = next
    }

    @ViewBuilder
    private func rows(for tab: String, states: [Int32: Bool]) -> some View {
        switch tab {
        case "Money":
            cheatToggle("No money", .noMoney, states)
            cheatToggle("Ignore price", .ignorePrice, states)
            cheatButton("Clear loan", 18) // clearLoan
            cheatButton("Add money", 16, 1000) // addMoney
        case "Park":
            cheatToggle("Sandbox mode", .sandboxMode, states)
            cheatToggle("Disable clearance checks", .disableClearanceChecks, states)
            cheatToggle("Disable support limits", .disableSupportLimits, states)
            cheatToggle("Build in pause mode", .buildInPauseMode, states)
            cheatToggle("Neverending marketing", .neverendingMarketing, states)
            cheatToggle("Disable grass growing", .disableGrassGrowing, states)
            cheatToggle("Disable plant aging", .disablePlantAging, states)
            cheatToggle("Disable vandalism", .disableVandalism, states)
            cheatToggle("Disable littering", .disableLittering, states)
            cheatButton("Own all land", 42)
            cheatButton("Remove litter", 27)
            cheatButton("Fix vandalism", 26)
            cheatButton("Win scenario", 34)
        case "Rides":
            cheatToggle("Unlock operating modes", .showAllOperatingModes, states)
            cheatToggle("Vehicles from other tracks", .showVehiclesFromOtherTrackTypes, states)
            cheatToggle("Disable train length limit", .disableTrainLengthLimit, states)
            cheatToggle("Chain lift on all track", .enableChainLiftOnAllTrack, states)
            cheatToggle("Disable brakes failure", .disableBrakesFailure, states)
            cheatToggle("Disable all breakdowns", .disableAllBreakdowns, states)
            cheatToggle("Ignore ride intensity", .ignoreRideIntensity, states)
            cheatToggle("All drawable track pieces", .enableAllDrawableTrackPieces, states)
            cheatToggle("Allow invalid heights", .allowTrackPlaceInvalidHeights, states)
            cheatToggle("Arbitrary ride type changes", .allowArbitraryRideTypeChanges, states)
            cheatToggle("Disable ride value aging", .disableRideValueAging, states)
            cheatToggle("Ignore research status", .ignoreResearchStatus, states)
            cheatToggle("Make all destructible", .makeDestructible, states)
            cheatButton("Renew rides", 29)
            cheatButton("Fix rides", 31)
        case "Guests":
            cheatButton("Remove all guests", 21)
            cheatButton("Generate tram (250)", 20, 250)
        default:
            cheatToggle("Freeze weather", .freezeWeather, states)
        }
    }

    private func cheatToggle(_ title: String, _ type: ChromeCheatType, _ states: [Int32: Bool]) -> some View {
        Toggle(title, isOn: Binding(
            get: { states[type.rawValue] ?? OpenRCT2ChromeCheatGet(type.rawValue) },
            set: { _ in
                OpenRCT2ChromeCheatToggle(type.rawValue)
                reload()
            }
        ))
        .chromePanelControl()
    }

    private func cheatButton(_ title: String, _ type: Int32, _ p1: Int64 = 0) -> some View {
        Button(title) {
            OpenRCT2ChromeCheatRun(type, p1, 0)
        }
        .chromePanelControl()
    }
}

// MARK: - Themes

struct ChromeThemesPanel: View {
    @State private var names: [String] = []
    @State private var active: Int = Int(OpenRCT2ChromeThemeGetActive())
    @State private var flags: UInt8 = OpenRCT2ChromeThemeGetFlags()

    var body: some View {
        ChromePanelForm(macPadding: 6) {
            Section("Preset") {
                Picker("Theme", selection: $active) {
                    ForEach(names.indices, id: \.self) { index in
                        Text(names[index]).tag(index)
                    }
                }
                .chromePanelControl()
                .onChange(of: active) { _, value in
                    OpenRCT2ChromeThemeSetActive(Int32(value))
                    flags = OpenRCT2ChromeThemeGetFlags()
                }
            }
            Section("Features") {
                flagToggle("Ride lights", 1 << 1)
                flagToggle("Park lights", 1 << 2)
                flagToggle("Alt scenario font", 1 << 3)
                flagToggle("Full bottom toolbar", 1 << 4)
                flagToggle("3D image buttons", 1 << 5)
            }
        }
        .onAppear { reload() }
    }

    private func flagToggle(_ title: String, _ bit: UInt8) -> some View {
        Toggle(title, isOn: Binding(
            get: { (flags & bit) != 0 },
            set: { _ in
                OpenRCT2ChromeThemeToggleFlag(bit)
                flags = OpenRCT2ChromeThemeGetFlags()
            }
        ))
        .chromePanelControl()
    }

    private func reload() {
        let count = Int(OpenRCT2ChromeThemeCount())
        names = (0..<count).map { index in
            chromeReadString(capacity: 128) { OpenRCT2ChromeThemeGetName(Int32(index), $0, $1) }
        }
        active = Int(OpenRCT2ChromeThemeGetActive())
        flags = OpenRCT2ChromeThemeGetFlags()
    }
}

// MARK: - Custom currency

struct ChromeCustomCurrencyPanel: View {
    @State private var rate: Double = Double(OpenRCT2ChromeCustomCurrencyGetRate())
    @State private var symbol: String = chromeReadString(capacity: 32) { OpenRCT2ChromeCustomCurrencyGetSymbol($0, $1) }
    @State private var affix: Int = Int(OpenRCT2ChromeCustomCurrencyGetAffix())

    var body: some View {
        ChromePanelForm {
            Section {
                HStack {
                    Text("Rate")
                    Spacer()
                    Stepper(value: $rate, in: 1...9999, step: 1) {
                        Text("\(Int(rate))")
                            .monospacedDigit()
                            .frame(minWidth: 40, alignment: .trailing)
                    }
                    .chromePanelControl()
                    .onChange(of: rate) { _, value in
                        OpenRCT2ChromeCustomCurrencySetRate(Int32(value))
                    }
                }
                TextField("Symbol", text: $symbol)
                    .chromePanelControl()
                    .onSubmit {
                        OpenRCT2ChromeCustomCurrencySetSymbol(symbol)
                    }
                    .onChange(of: symbol) { _, value in
                        OpenRCT2ChromeCustomCurrencySetSymbol(value)
                    }
                Picker("Affix", selection: $affix) {
                    Text("Prefix").tag(0)
                    Text("Suffix").tag(1)
                }
                .pickerStyle(.segmented)
                .chromePanelControl()
                .onChange(of: affix) { _, value in
                    OpenRCT2ChromeCustomCurrencySetAffix(Int32(value))
                }
            }
        }
    }
}

// MARK: - Debug paint

struct ChromeDebugPaintPanel: View {
    @State private var flags: [Bool] = (0..<7).map { OpenRCT2ChromeDebugPaintGet(Int32($0)) }

    private let labels = [
        "Show wide paths as ghost",
        "Show blocked tiles",
        "Show segment heights",
        "Show bound boxes",
        "Show dirty visuals",
        "Stable paint sort",
        "Force redraw",
    ]

    var body: some View {
        ChromePanelForm {
            ForEach(labels.indices, id: \.self) { index in
                Toggle(labels[index], isOn: binding(index))
                    .chromePanelControl()
            }
        }
    }

    private func binding(_ index: Int) -> Binding<Bool> {
        Binding(
            get: { flags[index] },
            set: { value in
                flags[index] = value
                OpenRCT2ChromeDebugPaintSet(Int32(index), value)
            }
        )
    }
}

// MARK: - Transparency

struct ChromeTransparencyPanel: View {
    @State private var mask: UInt32 = OpenRCT2ChromeTransparencyGet()

    private struct Row: Identifiable {
        let id: UInt32
        let title: String
    }

    private let seeThrough: [Row] = [
        .init(id: 1 << 0, title: "See-through vegetation"),
        .init(id: 1 << 1, title: "See-through scenery"),
        .init(id: 1 << 2, title: "See-through paths"),
        .init(id: 1 << 3, title: "See-through rides"),
        .init(id: 1 << 4, title: "See-through vehicles"),
        .init(id: 1 << 5, title: "See-through supports"),
        .init(id: 1 << 6, title: "See-through guests"),
        .init(id: 1 << 7, title: "See-through staff"),
    ]

    private let invisible: [Row] = [
        .init(id: 1 << 8, title: "Invisible vegetation"),
        .init(id: 1 << 9, title: "Invisible scenery"),
        .init(id: 1 << 10, title: "Invisible paths"),
        .init(id: 1 << 11, title: "Invisible rides"),
        .init(id: 1 << 12, title: "Invisible vehicles"),
        .init(id: 1 << 13, title: "Invisible supports"),
    ]

    var body: some View {
        ChromePanelForm {
            Section("See-through") {
                ForEach(seeThrough) { row in
                    Toggle(row.title, isOn: flagBinding(row.id))
                        .chromePanelControl()
                }
            }
            Section("Invisible") {
                ForEach(invisible) { row in
                    Toggle(row.title, isOn: flagBinding(row.id))
                        .chromePanelControl()
                }
            }
        }
        .onAppear { mask = OpenRCT2ChromeTransparencyGet() }
    }

    private func flagBinding(_ flag: UInt32) -> Binding<Bool> {
        Binding(
            get: { (mask & flag) != 0 },
            set: { _ in
                OpenRCT2ChromeTransparencyToggle(flag)
                mask = OpenRCT2ChromeTransparencyGet()
            }
        )
    }
}

// MARK: - View clipping

struct ChromeViewClippingPanel: View {
    @State private var enabled = OpenRCT2ChromeViewClippingGetEnabled()
    @State private var seeThrough = OpenRCT2ChromeViewClippingGetSeeThrough()
    @State private var height: Double = Double(OpenRCT2ChromeViewClippingGetHeight())

    var body: some View {
        ChromePanelForm(macPadding: 6) {
            Toggle("Enable height clipping", isOn: $enabled)
                .chromePanelControl()
                .onChange(of: enabled) { _, value in OpenRCT2ChromeViewClippingSetEnabled(value) }
            Section("Vertical") {
                HStack {
                    Text("Height")
                    Slider(value: $height, in: 0...255, step: 1)
                        .chromePanelControl()
                        .onChange(of: height) { _, value in OpenRCT2ChromeViewClippingSetHeight(Int32(value)) }
                    Text("\(Int(height))")
                        .monospacedDigit()
                        .frame(minWidth: 28, alignment: .trailing)
                }
                Toggle("See-through", isOn: $seeThrough)
                    .chromePanelControl()
                    .onChange(of: seeThrough) { _, value in OpenRCT2ChromeViewClippingSetSeeThrough(value) }
            }
            Section("Horizontal") {
                Button("Clear Selection") {
                    OpenRCT2ChromeViewClippingClearSelection()
                }
                .chromePanelControl()
                Text("Select Area stays on the park map (engine tool).")
                    .font(ChromePanelFont.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            // Opening the panel turns clipping on, as the classic window does.
            OpenRCT2ChromeViewClippingSetEnabled(true)
            enabled = OpenRCT2ChromeViewClippingGetEnabled()
            seeThrough = OpenRCT2ChromeViewClippingGetSeeThrough()
            height = Double(OpenRCT2ChromeViewClippingGetHeight())
        }
    }
}

// MARK: - Asset packs

struct ChromeAssetPacksPanel: View {
    @State private var names: [String] = []
    @State private var enabled: [Bool] = []
    @State private var selected: Int? = 0

    var body: some View {
        VStack(spacing: 6) {
            #if os(macOS)
            Text("High priority")
                .font(ChromePanelFont.header)
                .frame(maxWidth: .infinity, alignment: .leading)
            #endif
            List(selection: $selected) {
                #if os(iOS)
                Section {
                    packRows
                } header: {
                    Text("High priority")
                } footer: {
                    Text("Low priority")
                }
                #else
                packRows
                #endif
            }
            #if os(macOS)
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            #else
            .listStyle(.insetGrouped)
            #endif
            #if os(macOS)
            Text("Low priority")
                .font(ChromePanelFont.header)
                .frame(maxWidth: .infinity, alignment: .leading)
            #endif
            HStack {
                Button("Move Up") { move(-1) }
                    .chromePanelControl()
                    .disabled(selected == nil)
                Button("Move Down") { move(1) }
                    .chromePanelControl()
                    .disabled(selected == nil)
                Spacer()
                Button("Apply") {
                    OpenRCT2ChromeAssetPackApply()
                    reload()
                }
                .chromePanelControl()
            }
            #if os(iOS)
            .buttonStyle(.bordered)
            .padding(.horizontal)
            .padding(.bottom, 8)
            #endif
        }
        .chromePanelPadding(8)
        .onAppear { reload() }
        .onDisappear { OpenRCT2ChromeAssetPackApply() }
    }

    private var packRows: some View {
        ForEach(names.indices, id: \.self) { index in
            HStack {
                Toggle("", isOn: binding(index))
                    .labelsHidden()
                    .chromePanelControl()
                Text(names[index])
                    .font(ChromePanelFont.row)
            }
            .tag(index)
            .chromePanelSelectableRow(selected: selected == index) { selected = index }
        }
    }

    private func binding(_ index: Int) -> Binding<Bool> {
        Binding(
            get: { enabled.indices.contains(index) ? enabled[index] : false },
            set: { value in
                guard enabled.indices.contains(index) else { return }
                enabled[index] = value
                OpenRCT2ChromeAssetPackSetEnabled(Int32(index), value)
            }
        )
    }

    private func move(_ direction: Int) {
        guard let current = selected else { return }
        OpenRCT2ChromeAssetPackMove(Int32(current), Int32(direction))
        selected = max(0, min(names.count - 1, current + direction))
        reload()
    }

    private func reload() {
        let count = Int(OpenRCT2ChromeAssetPackCount())
        names = (0..<count).map { index in
            chromeReadString { OpenRCT2ChromeAssetPackGetName(Int32(index), $0, $1) }
        }
        enabled = (0..<count).map { OpenRCT2ChromeAssetPackGetEnabled(Int32($0)) }
    }
}

// MARK: - Shortcut keys

struct ChromeShortcutKeysPanel: View {
    private struct Item: Identifiable {
        let id: String
        let name: String
        let chord: String
    }

    @State private var items: [Item] = []
    @State private var selected: String?

    /// Recording a new chord needs a hardware keyboard event monitor (Mac).
    private var canChange: Bool { ChromePanels.presenter?.canChangeShortcuts ?? false }

    var body: some View {
        VStack(spacing: 6) {
            List(selection: $selected) {
                ForEach(items) { item in
                    HStack {
                        Text(item.name)
                            .font(ChromePanelFont.row)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(item.chord)
                            .font(ChromePanelFont.rowMono)
                            .foregroundStyle(.secondary)
                    }
                    .tag(item.id)
                    .contentShape(Rectangle())
                    .chromePanelSelectableRow(selected: selected == item.id) { selected = item.id }
                    #if os(macOS)
                    .onTapGesture(count: 2) {
                        change(item.id)
                    }
                    #endif
                }
            }
            #if os(macOS)
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            #else
            .listStyle(.insetGrouped)
            #endif
            HStack {
                if canChange {
                    Button("Change…") {
                        if let selected {
                            change(selected)
                        }
                    }
                    .chromePanelControl()
                    .disabled(selected == nil)
                }
                Button("Remove") {
                    if let selected {
                        OpenRCT2ChromeShortcutRemove(selected)
                        reload()
                    }
                }
                .chromePanelControl()
                .disabled(selected == nil)
                Spacer()
                Button("Reset All…") {
                    ChromePanels.confirm(
                        title: "Reset Shortcuts",
                        message: "Reset all shortcuts to defaults?",
                        confirmTitle: "Reset"
                    ) {
                        OpenRCT2ChromeShortcutResetAll()
                        reload()
                    }
                }
                .chromePanelControl()
            }
            #if os(iOS)
            .buttonStyle(.bordered)
            .padding(.horizontal)
            .padding(.bottom, 8)
            #endif
        }
        .chromePanelPadding(8)
        .onAppear { reload() }
    }

    private func change(_ id: String) {
        ChromePanels.presenter?.changeShortcut(id: id)
        reload()
    }

    private func reload() {
        let count = Int(OpenRCT2ChromeShortcutCount())
        items = (0..<count).map { index in
            Item(
                id: chromeReadString(capacity: 128) { OpenRCT2ChromeShortcutGetId(Int32(index), $0, $1) },
                name: chromeReadString { OpenRCT2ChromeShortcutGetName(Int32(index), $0, $1) },
                chord: chromeReadString(capacity: 128) { OpenRCT2ChromeShortcutGetChord(Int32(index), $0, $1) }
            )
        }
    }
}
