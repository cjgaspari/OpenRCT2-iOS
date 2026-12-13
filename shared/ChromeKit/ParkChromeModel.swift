/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

#if os(iOS)
/// The "Default Build view" setting (iPhone/iPad simplified layout).
enum ParkChromeBuildView: String, CaseIterable, Identifiable {
    /// The tray of build-tool bubbles that morphs out of the hammer.
    case bubbles
    /// The "All build tools" list sheet.
    case list

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bubbles: "Bubbles"
        case .list: "List"
        }
    }
}
#endif

/// Park status shared by the iPhone/iPad and Mac chrome: status strings,
/// pause/speed/mute, viewport flags, and whether a park is open. The engine
/// pushes state in through each platform's bridge; semantic actions go out
/// through `onAction` as `ChromeAction` codes.
@Observable
final class ParkChromeModel {
    var isParkOpen = false
    var isTitleStartupOpen = false
    var isPaused = false
    var isMuted = false
    var speed: UInt8 = 1
    var viewportFlags: UInt32 = 0
    var cash = "—"
    var guests = "—"
    var rating = "—"
    var date = "—"
    var temperature = "—"
    var weather = "—"
    var isShowingBuildTools = false
    var isShowingViewTools = false

    #if os(iOS)
    // Touch layout preferences (iPhone/iPad only).
    var swapBottomControls: Bool {
        didSet {
            UserDefaults.standard.set(swapBottomControls, forKey: Self.swapBottomControlsKey)
            onChromeLayoutChanged?()
        }
    }

    /// Never switch to the desktop (Mac-style) chrome on large screens.
    var alwaysSimplifiedLayout: Bool {
        didSet {
            UserDefaults.standard.set(alwaysSimplifiedLayout, forKey: Self.alwaysSimplifiedLayoutKey)
            onChromeLayoutChanged?()
        }
    }

    /// What the compact-layout Build hammer opens: the bubble tray or the
    /// "All build tools" list sheet.
    var defaultBuildView: ParkChromeBuildView {
        didSet {
            UserDefaults.standard.set(defaultBuildView.rawValue, forKey: Self.defaultBuildViewKey)
        }
    }

    @ObservationIgnored
    var onChromeLayoutChanged: (() -> Void)?

    private static let alwaysSimplifiedLayoutKey = "openrct2.touch.alwaysSimplifiedLayout"
    private static let defaultBuildViewKey = "openrct2.touch.defaultBuildView"

    private static let swapBottomControlsKey = "openrct2.touch.swapBottomControls"
    /// Retired manual Duo right-edge toggle; placement now comes from the
    /// ChromeRegion layout. Cleared once so the old value does not linger.
    private static let retiredDuoRightChromeKey = "openrct2.touch.usesDuoRightChrome"
    #endif

    @ObservationIgnored
    var onAction: ((Int32, Int32) -> Void)?

    #if os(iOS)
    @ObservationIgnored
    private var prefsObserver: NSObjectProtocol?
    #endif

    init() {
        #if os(iOS)
        swapBottomControls = UserDefaults.standard.bool(forKey: Self.swapBottomControlsKey)
        alwaysSimplifiedLayout = UserDefaults.standard.bool(forKey: Self.alwaysSimplifiedLayoutKey)
        defaultBuildView = UserDefaults.standard.string(forKey: Self.defaultBuildViewKey)
            .flatMap(ParkChromeBuildView.init(rawValue:)) ?? .bubbles
        UserDefaults.standard.removeObject(forKey: Self.retiredDuoRightChromeKey)
        prefsObserver = NotificationCenter.default.addObserver(
            forName: .openRCT2ChromePrefsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reloadLayoutPrefsFromDefaults()
        }
        #endif
    }

    deinit {
        #if os(iOS)
        if let prefsObserver {
            NotificationCenter.default.removeObserver(prefsObserver)
        }
        #endif
    }

    func setStatus(
        cash: String, guests: String, rating: String, date: String,
        temperature: String? = nil, weather: String? = nil
    ) {
        self.cash = cash
        self.guests = guests
        self.rating = rating
        self.date = date
        if let temperature {
            self.temperature = temperature
        }
        if let weather {
            self.weather = weather
        }
    }

    /// Sends a toolbar or menu command. Pause and mute flip at once so the
    /// button follows the tap before the next engine state push.
    func send(_ command: ChromeCommand) {
        queue(command.action, extra: command.extra)
        if command.action == .pause {
            isPaused.toggle()
        }
        if command.action == .toggleMute {
            isMuted.toggle()
        }
    }

    var speedLabel: String {
        "\(max(1, Int(speed)))x"
    }

    func presentBuildTools() {
        isShowingViewTools = false
        isShowingBuildTools = true
    }

    func presentViewTools() {
        isShowingBuildTools = false
        isShowingViewTools = true
    }

    func dismissToolsSheets() {
        isShowingBuildTools = false
        isShowingViewTools = false
    }

    func ensurePaused() {
        guard !isPaused else {
            return
        }
        isPaused = true
        queue(.pause)
    }

    func ensurePlaying() {
        guard isPaused else {
            return
        }
        isPaused = false
        queue(.pause)
    }

    func queueParkMenu(_ action: ChromeAction) {
        queue(action)
    }

    func queue(_ action: ChromeAction, extra: Int32 = ChromeAction.extraXor) {
        NSLog("[OpenRCT2Touch] native chrome: swift queued action %d extra %d", action.rawValue, extra)
        onAction?(action.rawValue, extra)
    }

    func isToggleOn(_ action: ChromeAction) -> Bool {
        switch action {
        case .viewUnderground:
            return viewportFlags & ChromeViewportFlag.undergroundInside != 0
        case .viewSeeThroughRides:
            return viewportFlags & ChromeViewportFlag.hideRides != 0
        case .viewSeeThroughScenery:
            return viewportFlags & ChromeViewportFlag.hideScenery != 0
        case .viewGuests:
            return viewportFlags & ChromeViewportFlag.hideGuests == 0
        case .viewStaff:
            return viewportFlags & ChromeViewportFlag.hideStaff == 0
        case .viewPathIssues:
            return viewportFlags & ChromeViewportFlag.highlightPathIssues != 0
        case .viewHeightMarks:
            return viewportFlags & ChromeViewportFlag.heightMarks != 0
        default:
            return false
        }
    }

    func setToggle(_ action: ChromeAction, isOn: Bool) {
        applyLocalFlag(action, isOn: isOn)
        queue(action, extra: isOn ? 1 : 0)
    }

    func toggleBinding(for action: ChromeAction) -> Binding<Bool> {
        Binding(
            get: { self.isToggleOn(action) },
            set: { self.setToggle(action, isOn: $0) }
        )
    }

    private func applyLocalFlag(_ action: ChromeAction, isOn: Bool) {
        switch action {
        case .viewUnderground:
            setFlag(ChromeViewportFlag.undergroundInside, enabled: isOn)
        case .viewSeeThroughRides:
            setFlag(ChromeViewportFlag.hideRides, enabled: isOn)
        case .viewSeeThroughScenery:
            setFlag(ChromeViewportFlag.hideScenery, enabled: isOn)
        case .viewGuests:
            setFlag(ChromeViewportFlag.hideGuests, enabled: !isOn)
        case .viewStaff:
            setFlag(ChromeViewportFlag.hideStaff, enabled: !isOn)
        case .viewPathIssues:
            setFlag(ChromeViewportFlag.highlightPathIssues, enabled: isOn)
        case .viewHeightMarks:
            setFlag(ChromeViewportFlag.heightMarks, enabled: isOn)
        default:
            break
        }
    }

    #if os(iOS)
    private func reloadLayoutPrefsFromDefaults() {
        let alwaysSimplified = UserDefaults.standard.bool(forKey: Self.alwaysSimplifiedLayoutKey)
        if alwaysSimplifiedLayout != alwaysSimplified {
            alwaysSimplifiedLayout = alwaysSimplified
        }
        let defaultBuild = UserDefaults.standard.string(forKey: Self.defaultBuildViewKey)
            .flatMap(ParkChromeBuildView.init(rawValue:)) ?? .bubbles
        if defaultBuildView != defaultBuild {
            defaultBuildView = defaultBuild
        }
    }
    #endif

    private func setFlag(_ flag: UInt32, enabled: Bool) {
        if enabled {
            viewportFlags |= flag
        } else {
            viewportFlags &= ~flag
        }
    }
}
