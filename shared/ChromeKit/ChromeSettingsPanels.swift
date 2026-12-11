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

struct ChromeOptionsPanel: View {
    private static let display = "Display"
    private static let rendering = "Rendering"
    private static let audio = "Audio"
    private static let interface = "Interface"
    private static let controls = "Controls"
    private static let misc = "Misc"
    private static let advanced = "Advanced"

    /// Interface holds only platform rows (the Mac glass HUD), so it is left
    /// out where the platform has none.
    private var tabs: [String] {
        var tabs = [Self.display, Self.rendering, Self.audio]
        if ChromePanels.presenter?.optionsInterfaceRows() != nil {
            tabs.append(Self.interface)
        }
        tabs += [Self.controls, Self.misc, Self.advanced]
        return tabs
    }

    var body: some View {
        ChromePanelTabs(tabs: tabs) { tab in
            rows(for: tab)
        }
    }

    @ViewBuilder
    private func rows(for tab: String) -> some View {
        switch tab {
        case Self.display:
            configToggle("Uncap FPS", .uncapFPS)
            configToggle("VSync", .useVSync)
            configToggle("Show FPS", .showFPS)
        case Self.rendering:
            configToggle("Landscape smoothing", .landscapeSmoothing)
            configToggle("Always show gridlines", .alwaysShowGridlines)
            configToggle("Day/night cycle", .dayNightCycle)
            configToggle("Light FX", .enableLightFx)
            configToggle("Weather effects", .renderWeatherEffects)
            configToggle("Weather gloom", .renderWeatherGloom)
            configToggle("Transparent water", .transparentWater)
            configToggle("Show guest purchases", .showGuestPurchases)
        case Self.audio:
            configToggle("Master sound", .masterSoundEnabled)
            configToggle("Sound effects", .soundEnabled)
            configToggle("Ride music", .rideMusicEnabled)
            configToggle("Audio focus", .audioFocus)
        case Self.interface:
            ChromePanels.presenter?.optionsInterfaceRows()
        case Self.controls:
            configToggle("Edge scrolling", .edgeScrolling)
            configToggle("Invert viewport drag", .invertViewportDrag)
            configToggle("Zoom to cursor", .zoomToCursor)
            configToggle("Trap cursor", .trapCursor)
        case Self.misc:
            configToggle("Auto staff placement", .autoStaffPlacement)
            configToggle("Auto-open shops", .autoOpenShops)
            configToggle("Real guest names", .showRealNamesOfGuests)
            configToggle("Real staff names", .showRealNamesOfStaff)
            configToggle("Confirmation prompt", .confirmationPrompt)
        default:
            configToggle("Debugging tools", .debuggingTools)
            configToggle("Allow early completion", .allowEarlyCompletion)
        }
    }

    private func configToggle(_ title: String, _ key: ChromeConfigKey) -> some View {
        Toggle(title, isOn: Binding(
            get: { OpenRCT2ChromeConfigGetBool(key.rawValue) },
            set: { value in
                OpenRCT2ChromeConfigSetBool(key.rawValue, value)
                OpenRCT2ChromeConfigSave()
                NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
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
