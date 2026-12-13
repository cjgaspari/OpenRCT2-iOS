/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Interface preferences shared by the Mac and iPhone/iPad chrome (moved from
 * the Mac MacUILab.swift / MacGlassPanelStyle.swift / MacGlassChrome.swift):
 * UI Lab native-vs-classic surfaces, glass HUD size / toast edge / icon tint,
 * glass toolbar button visibility, and the live Glass Style Lab knobs. All
 * keys and defaults are unchanged ("openrct2.mac.ui.*").
 *****************************************************************************/

import SwiftUI

enum ChromeToolbarIconMode: String, CaseIterable, Identifiable {
    case systemSF = "sf"
    case nativeInGame = "native"

    static let defaultsKey = "openrct2.mac.glass.iconMode"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .systemSF: return "SF Symbols"
        case .nativeInGame: return "In-game Icons"
        }
    }

    static var current: ChromeToolbarIconMode {
        get {
            let raw = UserDefaults.standard.string(forKey: defaultsKey) ?? ChromeToolbarIconMode.nativeInGame.rawValue
            return ChromeToolbarIconMode(rawValue: raw) ?? .nativeInGame
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey)
            NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
        }
    }
}

enum ChromeToolbarCluster: String, CaseIterable, Identifiable {
    case playback
    case camera
    case construct
    case manage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .playback: return "Playback"
        case .camera: return "Camera"
        case .construct: return "Build"
        case .manage: return "Manage"
        }
    }

    var defaultsKey: String {
        "openrct2.mac.ui.toolbar.order.\(rawValue)"
    }

    var defaultItems: [ChromeToolbarItem] {
        switch self {
        case .playback: return ChromeToolbarItem.playback
        case .camera: return ChromeToolbarItem.camera
        case .construct: return ChromeToolbarItem.construct
        case .manage: return ChromeToolbarItem.manage
        }
    }
}

// MARK: - UI Lab surfaces

/// Every native surface has a switch back to the classic engine window.
enum ChromeUISurface: String, CaseIterable, Identifiable {
    // Title & chrome
    case titleStartup
    case parkChrome
    case menuBar
    // Dialogs / toasts
    case alerts
    case progress
    case news
    // Browsers
    case scenarioSelect
    case loadPark
    case savePark
    // Panels / windows
    case options
    case cheats
    case about
    case themes
    case shortcuts
    case assetPacks
    case viewClipping
    case customCurrency
    case changelog
    case networkStatus
    case newCampaign
    case objectLoadError
    case debugPaint
    case transparency

    var id: String { rawValue }

    var title: String {
        switch self {
        case .titleStartup: return "Title / startup"
        case .parkChrome: return "Park glass HUD"
        case .menuBar: return "macOS menu bar"
        case .alerts: return "Alerts / confirms"
        case .progress: return "Progress / loading"
        case .news: return "Recent news"
        case .scenarioSelect: return "Scenario select"
        case .loadPark: return "Load saved game"
        case .savePark: return "Save / Save As"
        case .options: return "Options"
        case .cheats: return "Cheats"
        case .about: return "About"
        case .themes: return "Themes"
        case .shortcuts: return "Shortcut keys"
        case .assetPacks: return "Asset packs"
        case .viewClipping: return "View clipping"
        case .customCurrency: return "Custom currency"
        case .changelog: return "Changelog"
        case .networkStatus: return "Network status"
        case .newCampaign: return "New campaign"
        case .objectLoadError: return "Object load error"
        case .debugPaint: return "Debug paint"
        case .transparency: return "Transparency"
        }
    }

    var group: String {
        switch self {
        case .titleStartup, .parkChrome, .menuBar:
            return "Title & chrome"
        case .alerts, .progress, .news:
            return "Dialogs"
        case .scenarioSelect, .loadPark, .savePark:
            return "Browsers"
        default:
            return "Panels"
        }
    }

    /// Default: native on, except progress prefers classic in-game indicator.
    var defaultNative: Bool {
        self != .progress
    }

    /// The Mac title chrome, glass HUD and menu bar have no iPhone/iPad
    /// counterpart with a classic fallback.
    var isAvailable: Bool {
        #if os(macOS)
        return true
        #else
        switch self {
        case .titleStartup, .parkChrome, .menuBar: return false
        default: return true
        }
        #endif
    }
}

enum ChromeNewsToastEdge: String, CaseIterable, Identifiable {
    case bottom
    case top

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bottom: return "Bottom"
        case .top: return "Top"
        }
    }
}

// MARK: - UI Lab and glass HUD preferences

@MainActor
@Observable
final class ChromeUILabPrefs {
    static let shared = ChromeUILabPrefs()

    /// Platform reaction to a surface switch (the Mac rebuilds its title
    /// chrome / glass HUD / menu bar). `toggled` is false for Reset.
    static var onSurfaceChanged: ((ChromeUISurface, _ enabled: Bool, _ toggled: Bool) -> Void)?

    private let defaults = UserDefaults.standard
    private let prefix = "openrct2.mac.ui.native."
    private let toastEdgeKey = "openrct2.mac.ui.newsToastEdge"
    private let glassScaleKey = "openrct2.mac.ui.glassChromeScale"
    private let tintIconsKey = "openrct2.mac.ui.tintToolbarIcons"

    /// Bumped when a glass toolbar button is shown or hidden (stored in
    /// UserDefaults, outside observation).
    var toolbarEpoch = 0

    /// When true, progress falls back to the classic engine window (CJ default).
    var preferClassicProgress: Bool {
        didSet { defaults.set(preferClassicProgress, forKey: prefix + "preferClassicProgress") }
    }

    /// News / error toast edge on the park glass HUD.
    var newsToastEdge: ChromeNewsToastEdge {
        didSet {
            defaults.set(newsToastEdge.rawValue, forKey: toastEdgeKey)
            NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
        }
    }

    /// Liquid Glass HUD size. 1.0 = current default (smallest); independent of classic `window_scale`.
    var glassChromeScale: Double {
        didSet {
            let clamped = Self.clampGlassScale(glassChromeScale)
            if clamped != glassChromeScale {
                glassChromeScale = clamped
                return
            }
            defaults.set(glassChromeScale, forKey: glassScaleKey)
            NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
        }
    }

    /// Soft group-color icon tint on glass toolbar (default off).
    var tintToolbarIcons: Bool {
        didSet {
            defaults.set(tintToolbarIcons, forKey: tintIconsKey)
            NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
        }
    }

    var toolbarIconMode: ChromeToolbarIconMode {
        didSet {
            defaults.set(toolbarIconMode.rawValue, forKey: ChromeToolbarIconMode.defaultsKey)
            NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
        }
    }

    private var nativeBySurface: [String: Bool]

    static func clampGlassScale(_ value: Double) -> Double {
        min(2.0, max(1.0, (value * 4.0).rounded() / 4.0))
    }

    init() {
        var map: [String: Bool] = [:]
        for surface in ChromeUISurface.allCases {
            let key = prefix + surface.rawValue
            if defaults.object(forKey: key) == nil {
                defaults.set(surface.defaultNative, forKey: key)
            }
            map[surface.rawValue] = defaults.bool(forKey: key)
        }
        nativeBySurface = map
        if defaults.object(forKey: prefix + "preferClassicProgress") == nil {
            defaults.set(true, forKey: prefix + "preferClassicProgress")
        }
        preferClassicProgress = defaults.bool(forKey: prefix + "preferClassicProgress")
        if let raw = defaults.string(forKey: toastEdgeKey),
           let edge = ChromeNewsToastEdge(rawValue: raw)
        {
            newsToastEdge = edge
        } else {
            newsToastEdge = .bottom
        }
        if defaults.object(forKey: glassScaleKey) == nil {
            glassChromeScale = 1.0
        } else {
            glassChromeScale = Self.clampGlassScale(defaults.double(forKey: glassScaleKey))
        }
        if defaults.object(forKey: tintIconsKey) == nil {
            tintToolbarIcons = false
        } else {
            tintToolbarIcons = defaults.bool(forKey: tintIconsKey)
        }
        toolbarIconMode = ChromeToolbarIconMode.current
    }

    func isNativeEnabled(_ surface: ChromeUISurface) -> Bool {
        if surface == .progress, preferClassicProgress {
            return false
        }
        return nativeBySurface[surface.rawValue] ?? surface.defaultNative
    }

    func binding(for surface: ChromeUISurface) -> Binding<Bool> {
        Binding(
            get: { self.nativeBySurface[surface.rawValue] ?? surface.defaultNative },
            set: { newValue in
                self.nativeBySurface[surface.rawValue] = newValue
                self.defaults.set(newValue, forKey: self.prefix + surface.rawValue)
                Self.onSurfaceChanged?(surface, newValue, true)
            }
        )
    }

    func resetDefaults() {
        for surface in ChromeUISurface.allCases {
            nativeBySurface[surface.rawValue] = surface.defaultNative
            defaults.set(surface.defaultNative, forKey: prefix + surface.rawValue)
            Self.onSurfaceChanged?(surface, surface.defaultNative, false)
        }
        preferClassicProgress = true
        newsToastEdge = .bottom
        glassChromeScale = 1.0
        tintToolbarIcons = false
        toolbarIconMode = .nativeInGame
    }
}

/// C++ Present gates (chrome-core NativeSurfaceEnabled): false = classic
/// engine UI. Reads UserDefaults directly, so it is safe from any thread
/// (JobPool / BackgroundWorker call it during load).
func chromeUINativeEnabled(_ id: String) -> Bool {
    let prefix = "openrct2.mac.ui.native."
    let defaults = UserDefaults.standard

    // Progress: classic preferred by default (mirrors ChromeUILabPrefs).
    if id == "progress" {
        if defaults.object(forKey: prefix + "preferClassicProgress") == nil
            || defaults.bool(forKey: prefix + "preferClassicProgress")
        {
            return false
        }
    }

    let key = prefix + id
    if defaults.object(forKey: key) == nil {
        // Default native on for every surface except progress.
        return id != "progress"
    }
    return defaults.bool(forKey: key)
}

@_cdecl("OpenRCT2ChromeUINativeEnabled")
func OpenRCT2ChromeUINativeEnabled(_ surfaceId: UnsafePointer<CChar>?) -> Bool {
    guard let surfaceId else { return true }
    return chromeUINativeEnabled(String(cString: surfaceId))
}

// MARK: - Glass toolbar button visibility

/// Glass toolbar visibility: Options / UI Lab overrides over classic config.
extension ChromeToolbarItem {
    var visibilityDefaultsKey: String {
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
        guard let classicConfigKey else { return true }
        return OpenRCT2ChromeConfigGetBool(classicConfigKey.rawValue)
    }

    private var classicConfigKey: ChromeConfigKey? {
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

    @MainActor
    func setShownByConfig(_ shown: Bool) {
        let defaults = UserDefaults.standard
        switch self {
        case .zoomIn, .zoomOut:
            // Classic zoom is one flag for both buttons.
            defaults.set(shown, forKey: ChromeToolbarItem.zoomIn.visibilityDefaultsKey)
            defaults.set(shown, forKey: ChromeToolbarItem.zoomOut.visibilityDefaultsKey)
        default:
            defaults.set(shown, forKey: visibilityDefaultsKey)
        }
        if let classicConfigKey {
            OpenRCT2ChromeConfigSetBool(classicConfigKey.rawValue, shown)
            OpenRCT2ChromeConfigSave()
        }
        ChromeUILabPrefs.shared.toolbarEpoch += 1
        NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
    }

    @MainActor
    var shownBinding: Binding<Bool> {
        Binding(
            get: { self.isShownByConfig },
            set: { self.setShownByConfig($0) }
        )
    }

    static func ordered(in group: ChromeToolbarCluster) -> [ChromeToolbarItem] {
        let defaults = UserDefaults.standard
        let fallback = group.defaultItems
        guard let rawItems = defaults.array(forKey: group.defaultsKey) else {
            return fallback
        }

        let decoded: [ChromeToolbarItem] = rawItems.compactMap { value in
            switch value {
            case let number as NSNumber:
                return ChromeToolbarItem(rawValue: number.int32Value)
            case let raw as Int:
                return ChromeToolbarItem(rawValue: Int32(raw))
            default:
                return nil
            }
        }

        var seen = Set<ChromeToolbarItem>()
        let filtered = decoded.filter { item in
            guard fallback.contains(item), seen.insert(item).inserted else {
                return false
            }
            return true
        }

        guard !filtered.isEmpty else {
            return fallback
        }
        if filtered.count == fallback.count {
            return filtered
        }
        return filtered + fallback.filter { !seen.contains($0) }
    }

    @MainActor
    static func setOrder(_ items: [ChromeToolbarItem], in group: ChromeToolbarCluster) {
        let sanitized = sanitize(items, for: group)
        UserDefaults.standard.set(sanitized.map { $0.rawValue }, forKey: group.defaultsKey)
        ChromeUILabPrefs.shared.toolbarEpoch += 1
        NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
    }

    @MainActor
    static func move(_ item: ChromeToolbarItem, in group: ChromeToolbarCluster, delta: Int) {
        guard delta != 0 else { return }
        var items = ordered(in: group)
        guard let index = items.firstIndex(of: item) else { return }
        let target = index + delta
        guard target >= 0, target < items.count else { return }
        items.swapAt(index, target)
        setOrder(items, in: group)
    }

    @MainActor
    static func restoreToolbarCustomizationDefaults() {
        let defaults = UserDefaults.standard
        for item in Self.optionsList {
            defaults.removeObject(forKey: item.visibilityDefaultsKey)
        }
        for group in ChromeToolbarCluster.allCases {
            defaults.removeObject(forKey: group.defaultsKey)
        }
        ChromeUILabPrefs.shared.toolbarEpoch += 1
        NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
    }

    private static func sanitize(_ items: [ChromeToolbarItem], for group: ChromeToolbarCluster) -> [ChromeToolbarItem] {
        let fallback = group.defaultItems
        var seen = Set<ChromeToolbarItem>()
        let filtered = items.filter { item in
            guard fallback.contains(item), seen.insert(item).inserted else {
                return false
            }
            return true
        }
        if filtered.isEmpty {
            return fallback
        }
        return filtered + fallback.filter { !seen.contains($0) }
    }

    /// Whether the iPhone/iPad glass toolbar can show this button at all:
    /// multiplayer is outside the touch release.
    var isAvailableOnThisPlatform: Bool {
        #if os(macOS)
        return true
        #else
        return self != .network && self != .chat
        #endif
    }
}

// MARK: - Glass Style Lab knobs

/// Live-tunable mid-legibility Liquid Glass knobs (CJ Glass Style Lab). The
/// knob values are the base of the shared ChromeKit glass tokens on both
/// platforms (`ChromeGlassStyleLabScope`); the Mac also applies them to its
/// AppKit glass panels.
@MainActor
@Observable
final class ChromeGlassStyleKnobs {
    static let shared = ChromeGlassStyleKnobs()

    /// Platform hook after any knob edit (the Mac re-styles its NSGlassEffectViews).
    static var onApply: (() -> Void)?

    // Glass chrome — locked CJ Lab defaults (2026-11-24), now the shared
    // ChromeKit token set (`ChromeGlassTokens.standard`). Knobs stay live for
    // the Style Lab; Reset returns them to the shared tokens.
    var useClearGlass: Bool = ChromeGlassTokens.standard.usesClearGlass // Regular glass
    var cornerRadius: Double = Double(ChromeGlassTokens.standard.cornerRadius)
    var tintEnabled: Bool = false
    var tintHue: Double = 0.55
    var tintSaturation: Double = 0.20
    var tintBrightness: Double = 0.35
    var tintOpacity: Double = 0.30

    // Text plates
    var dimmingOpacity: Double = ChromeGlassTokens.standard.plateDimmingOpacity
    var localizedFrost: Bool = ChromeGlassTokens.standard.usesLocalizedFrost
    var useThinMaterial: Bool = ChromeGlassTokens.standard.usesPlateMaterial
    var materialOpacity: Double = ChromeGlassTokens.standard.plateMaterialOpacity
    var plateCornerRadius: Double = Double(ChromeGlassTokens.standard.plateCornerRadius)

    // Labels
    var primaryWhite: Double = ChromeGlassTokens.standard.primaryLabelOpacity
    var secondaryWhite: Double = ChromeGlassTokens.standard.secondaryLabelOpacity
    var forceDarkAqua: Bool = true

    /// Current knob values as shared ChromeKit tokens.
    var tokens: ChromeGlassTokens {
        var tokens = ChromeGlassTokens.standard
        tokens.usesClearGlass = useClearGlass
        tokens.cornerRadius = CGFloat(cornerRadius)
        tokens.plateDimmingOpacity = dimmingOpacity
        tokens.usesLocalizedFrost = localizedFrost
        tokens.usesPlateMaterial = useThinMaterial
        tokens.plateMaterialOpacity = materialOpacity
        tokens.plateCornerRadius = CGFloat(plateCornerRadius)
        tokens.primaryLabelOpacity = primaryWhite
        tokens.secondaryLabelOpacity = secondaryWhite
        return tokens
    }

    var primaryLabel: Color { Color.white.opacity(primaryWhite) }
    var secondaryLabel: Color { Color.white.opacity(secondaryWhite) }

    func resetDefaults() {
        let tokens = ChromeGlassTokens.standard
        useClearGlass = tokens.usesClearGlass
        cornerRadius = Double(tokens.cornerRadius)
        tintEnabled = false
        tintHue = 0.55
        tintSaturation = 0.20
        tintBrightness = 0.35
        tintOpacity = 0.30
        dimmingOpacity = tokens.plateDimmingOpacity
        localizedFrost = tokens.usesLocalizedFrost
        useThinMaterial = tokens.usesPlateMaterial
        materialOpacity = tokens.plateMaterialOpacity
        plateCornerRadius = Double(tokens.plateCornerRadius)
        primaryWhite = tokens.primaryLabelOpacity
        secondaryWhite = tokens.secondaryLabelOpacity
        forceDarkAqua = true
        applyChrome()
    }

    /// Call after any knob edit so platform glass chrome updates immediately.
    func applyChrome() {
        Self.onApply?()
    }
}

/// Injects the live Style Lab knobs as the shared ChromeKit glass token base.
struct ChromeGlassStyleLabScope: ViewModifier {
    @Bindable private var knobs = ChromeGlassStyleKnobs.shared

    func body(content: Content) -> some View {
        content.environment(\.chromeGlassBase, knobs.tokens)
    }
}

extension View {
    /// Shared glass tokens follow the Glass Style Lab knobs in this subtree.
    func chromeGlassStyleLabTokens() -> some View {
        modifier(ChromeGlassStyleLabScope())
    }
}
