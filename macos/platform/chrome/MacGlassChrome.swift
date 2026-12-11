/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Locked UX (CJ): Option 1 gold layered dual-top Liquid Glass — separate
 * horizontal capsules matching kWidgetOrderLeftGroup / RightGroup. No full-span
 * top clear bar. Uniform .glass buttons (Construct ride not prominent).
 * Buttons keep the classic TopToolbar order and ids (icon names, visibility
 * defaults); every click sends a shared `ChromeCommand`.
 *****************************************************************************/

import AppKit
import SwiftUI

/// The Mac toolbar uses the shared ChromeKit toolbar items.
typealias MacToolbarWIDX = ChromeToolbarItem
typealias MacToolbarIconStore = ChromeToolbarIconStore

/// Mac toolbar visibility: Options / UI Lab overrides over classic config.
extension ChromeToolbarItem {
    fileprivate var visibilityDefaultsKey: String {
        "openrct2.mac.ui.toolbar.visible.\(rawValue)"
    }

    /// Glass visibility: UserDefaults override, else classic config seed / on.
    var isShownByConfig: Bool {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: visibilityDefaultsKey) != nil {
            return defaults.bool(forKey: visibilityDefaultsKey)
        }
        return classicSeedVisible
    }

    /// Classic Options seeds for optional buttons; everything else defaults on.
    private var classicSeedVisible: Bool {
        switch self {
        case .mute:
            return OpenRCT2MacNativeConfigGetBool(MacConfigKey.toolbarShowMute.rawValue)
        case .chat:
            return OpenRCT2MacNativeConfigGetBool(MacConfigKey.toolbarShowChat.rawValue)
        case .research:
            return OpenRCT2MacNativeConfigGetBool(MacConfigKey.toolbarShowResearch.rawValue)
        case .cheats:
            return OpenRCT2MacNativeConfigGetBool(MacConfigKey.toolbarShowCheats.rawValue)
        case .news:
            return OpenRCT2MacNativeConfigGetBool(MacConfigKey.toolbarShowNews.rawValue)
        case .zoomIn, .zoomOut:
            return OpenRCT2MacNativeConfigGetBool(MacConfigKey.toolbarShowZoom.rawValue)
        case .rotateAntiClockwise:
            return OpenRCT2MacNativeConfigGetBool(MacConfigKey.toolbarShowRotateAnticlockwise.rawValue)
        case .finances:
            return OpenRCT2MacNativeConfigGetBool(MacConfigKey.toolbarShowFinances.rawValue)
        case .debug:
            return OpenRCT2MacNativeConfigGetBool(MacConfigKey.debuggingTools.rawValue)
        default:
            return true
        }
    }

    private var classicConfigKey: MacConfigKey? {
        switch self {
        case .mute: return .toolbarShowMute
        case .chat: return .toolbarShowChat
        case .research: return .toolbarShowResearch
        case .cheats: return .toolbarShowCheats
        case .news: return .toolbarShowNews
        case .zoomIn, .zoomOut: return .toolbarShowZoom
        case .rotateAntiClockwise: return .toolbarShowRotateAnticlockwise
        case .finances: return .toolbarShowFinances
        case .debug: return .debuggingTools
        default: return nil
        }
    }

    func setShownByConfig(_ shown: Bool) {
        let defaults = UserDefaults.standard
        switch self {
        case .zoomIn, .zoomOut:
            // Classic zoom is one flag for both buttons.
            defaults.set(shown, forKey: MacToolbarWIDX.zoomIn.visibilityDefaultsKey)
            defaults.set(shown, forKey: MacToolbarWIDX.zoomOut.visibilityDefaultsKey)
        default:
            defaults.set(shown, forKey: visibilityDefaultsKey)
        }
        if let classicConfigKey {
            OpenRCT2MacNativeConfigSetBool(classicConfigKey.rawValue, shown)
            OpenRCT2MacNativeConfigSave()
        }
        NotificationCenter.default.post(name: .openRCT2MacChromePrefsDidChange, object: nil)
    }

    var shownBinding: Binding<Bool> {
        Binding(
            get: { self.isShownByConfig },
            set: { self.setShownByConfig($0) }
        )
    }

}

@MainActor
final class MacParkChromeModel: ObservableObject {
    /// Shared ChromeKit park state (status, pause/mute/speed). Observation
    /// tracks reads through the forwarding properties below, so SwiftUI views
    /// that read them refresh without `@Published`.
    let park = ParkChromeModel()

    var statusCash: String {
        get { park.cash }
        set { park.cash = newValue }
    }
    var statusGuests: String {
        get { park.guests }
        set { park.guests = newValue }
    }
    var statusRating: String {
        get { park.rating }
        set { park.rating = newValue }
    }
    var statusDate: String {
        get { park.date }
        set { park.date = newValue }
    }
    var statusTemp: String {
        get { park.temperature }
        set { park.temperature = newValue }
    }
    var statusWeather: String {
        get { park.weather }
        set { park.weather = newValue }
    }
    var isPaused: Bool {
        get { park.isPaused }
        set { park.isPaused = newValue }
    }
    var isMuted: Bool {
        get { park.isMuted }
        set { park.isMuted = newValue }
    }
    var speed: UInt8 {
        get { park.speed }
        set { park.speed = newValue }
    }
    @Published var iconMode: MacToolbarIconMode = MacToolbarIconMode.current
    @Published var versionString: String = "OpenRCT2"
    /// In-game glass HUD (toolbar + status). Off on title or when UI Lab disables parkChrome.
    @Published var showParkChrome: Bool = true
    /// Native title/startup chrome. Off when UI Lab reverts title to classic.
    @Published var showTitleChrome: Bool = false

    /// Liquid Glass toast (news ticker + errors). Edge from Options / UI Lab.
    @Published var toastKind: MacToastKind = .news
    @Published var toastMessage: String = ""
    @Published var toastVisible: Bool = false
    @Published var toastShowSubject: Bool = false
    @Published var toastShowLocate: Bool = false
    /// Bumped when Options / UI Lab chrome prefs change (toolbar icons, toast edge).
    @Published var prefsEpoch: UInt = 0

    private let onAction: (Int32, Int32) -> Void
    private var errorDismissTask: Task<Void, Never>?
    private var prefsObserver: NSObjectProtocol?

    init(onAction: @escaping (Int32, Int32) -> Void) {
        self.onAction = onAction
        MenuTarget.shared.onIconModeChanged = { [weak self] in
            self?.iconMode = MacToolbarIconMode.current
        }
        prefsObserver = NotificationCenter.default.addObserver(
            forName: .openRCT2MacChromePrefsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.prefsEpoch &+= 1
            }
        }
    }

    deinit {
        if let prefsObserver {
            NotificationCenter.default.removeObserver(prefsObserver)
        }
    }

    func setNewsToast(message: String, showSubject: Bool, showLocate: Bool) {
        // Error toasts win until auto-dismiss; don't clobber with empty news.
        if toastVisible, toastKind == .error { return }
        if message.isEmpty {
            if toastKind == .news {
                toastVisible = false
                toastMessage = ""
            }
            return
        }
        toastKind = .news
        toastMessage = message
        toastShowSubject = showSubject
        toastShowLocate = showLocate
        toastVisible = true
    }

    func setErrorToast(message: String, autoDismissSeconds: Double = 8) {
        errorDismissTask?.cancel()
        toastKind = .error
        toastMessage = message
        toastShowSubject = false
        toastShowLocate = false
        toastVisible = true
        errorDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(autoDismissSeconds))
            guard !Task.isCancelled else { return }
            if toastKind == .error {
                toastVisible = false
                toastMessage = ""
            }
        }
    }

    func dismissToast() {
        errorDismissTask?.cancel()
        toastVisible = false
        toastMessage = ""
    }

    func toastSubject() {
        send(ChromeCommand(.newsSubject))
    }

    func toastLocate() {
        send(ChromeCommand(.newsLocate))
    }

    /// Sends a command to the C++ chrome core. Pause and mute flip at once so
    /// the button state follows the click before the next status tick.
    func send(_ command: ChromeCommand) {
        if command.action == .about {
            MacAboutPanel.show()
            return
        }
        onAction(command.action.rawValue, command.extra)
        if command.action == .pause {
            isPaused.toggle()
        }
        if command.action == .toggleMute {
            isMuted.toggle()
        }
    }

    func queue(_ widx: MacToolbarWIDX) {
        if let command = widx.command {
            send(command)
        }
    }

    func queueTitle(_ action: MacChromeTitleAction, extra: Int32 = 0) {
        onAction(action.command.action.rawValue, extra)
    }

    func setVersion(_ version: String) {
        versionString = version
        MacAboutPanel.versionString = version
    }

    func handleToolbarClick(_ widx: MacToolbarWIDX, buttonView: NSView?) {
        if MacToolbarMenus.isMenuWidget(widx) {
            MacToolbarMenus.popUp(for: widx, relativeTo: buttonView) { [weak self] command in
                self?.send(command)
            }
            return
        }
        queue(widx)
    }
}

/// Option 1 north star: layered dual-top capsules + bottom ParkInfo / DateInfo.
struct MacParkChromeOverlay: View {
    @ObservedObject var model: MacParkChromeModel

    var body: some View {
        Group {
            if model.showTitleChrome {
                // Classic title layout fills the window (logo/options/actions/exit/version).
                MacTitleChromeLayout(model: model)
            } else {
                VStack(spacing: 0) {
                    if model.showParkChrome {
                        VStack(spacing: 6) {
                            if toastEdge == .top {
                                toastBar(edge: .top)
                                    .frame(maxWidth: .infinity)
                            }
                            topChrome
                        }
                        .padding(.top, 4)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, alignment: .top)
                    }
                    Spacer(minLength: 0)
                    if model.showParkChrome {
                        bottomChrome
                            .padding(.horizontal, 14)
                            .padding(.bottom, 12)
                            .frame(maxWidth: .infinity, alignment: .bottom)
                    }
                }
                .animation(.snappy, value: model.toastVisible)
                .animation(.snappy, value: toastEdge)
                .animation(.snappy, value: chromeScale)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(true)
    }

    private var toastEdge: MacNewsToastEdge {
        _ = model.prefsEpoch
        return MacUILabPrefs.shared.newsToastEdge
    }

    /// 1.0 = default smallest glass HUD; independent of classic `window_scale`.
    private var chromeScale: CGFloat {
        _ = model.prefsEpoch
        return CGFloat(MacUILabPrefs.shared.glassChromeScale)
    }

    /// Shared toolbar inputs from the Mac model and Options / UI Lab prefs.
    private var toolbarContext: DesktopToolbarContext {
        _ = model.prefsEpoch
        var context = DesktopToolbarContext()
        context.isPaused = model.isPaused
        context.isMuted = model.isMuted
        context.speed = model.speed
        context.useInGameIcons = model.iconMode == .nativeInGame
        context.tintIcons = MacUILabPrefs.shared.tintToolbarIcons
        context.scale = chromeScale
        context.isShown = { $0.isShownByConfig }
        context.onClick = { [model] item, anchor in
            model.handleToolbarClick(item, buttonView: anchor.view)
        }
        return context
    }

    /// In-bounds top toolbar: scales button metrics, overflows into `…` menus.
    private var topChrome: some View {
        let _ = model.prefsEpoch
        return GeometryReader { geo in
            DesktopToolbar(availableWidth: geo.size.width, context: toolbarContext)
        }
        .frame(height: 36 * chromeScale + 16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("openrct2.mac.desktopToolbar")
    }

    private var bottomChrome: some View {
        VStack(spacing: 10) {
            if toastEdge == .bottom {
                toastBar(edge: .bottom)
                    .frame(maxWidth: .infinity)
            }
            GeometryReader { geo in
                let scale = min(chromeScale, max(1.0, geo.size.width / 520))
                GlassEffectContainer(spacing: 24 * scale) {
                    HStack(alignment: .bottom, spacing: 12) {
                        ChromeParkStatusPill(
                            cash: model.statusCash,
                            guests: model.statusGuests,
                            rating: model.statusRating,
                            scale: scale
                        )
                        Spacer(minLength: 8)
                        ChromeDateWeatherPill(
                            date: model.statusDate,
                            temperature: model.statusTemp,
                            weather: model.statusWeather,
                            scale: scale
                        )
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
            .frame(height: 44 * chromeScale)
        }
    }

    @ViewBuilder
    private func toastBar(edge: MacNewsToastEdge) -> some View {
        if model.toastVisible, !model.toastMessage.isEmpty {
            MacGlassToastBar(
                kind: model.toastKind,
                message: model.toastMessage,
                showSubject: model.toastShowSubject,
                showLocate: model.toastShowLocate,
                onSubject: { model.toastSubject() },
                onLocate: { model.toastLocate() },
                onDismiss: { model.dismissToast() }
            )
            .frame(maxWidth: .infinity)
            .transition(.move(edge: edge == .top ? .top : .bottom).combined(with: .opacity))
        }
    }
}
