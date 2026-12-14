/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Native panels shared by the Mac and iPhone/iPad chrome: the panel kinds, the
 * presenter each platform registers, and the C bridges to the shared C++
 * core (shared/chrome-core/ChromePanels.{h,cpp}).
 *****************************************************************************/

import SwiftUI

// MARK: - Panel kinds and requests

/// Mirrors `OpenRCT2::Ui::Chrome::ChromePanelKind` (raw values are stable).
enum ChromePanelKind: Int32 {
    case options = 1
    case cheats = 2
    case themes = 3
    case newCampaign = 4
    case recentNews = 5
    case about = 6
    case objectLoadError = 7
    case shortcutKeys = 8
    case customCurrency = 9
    case debugPaint = 10
    case transparency = 11
    case viewClipping = 12
    case assetPacks = 13
    case changelog = 14
    case progress = 15
    case networkStatus = 16
    /// Developer labs (Develop / Debug menus, debugging tools on).
    case glassStyleLab = 17
    case uiLab = 18

    /// Progress and network status are non-blocking status surfaces.
    var isStatus: Bool { self == .progress || self == .networkStatus }

    func title(arg: Int32) -> String {
        switch self {
        case .options: return "Options"
        case .cheats: return "Cheats"
        case .themes: return "Themes"
        case .newCampaign: return "New Campaign"
        case .recentNews: return "Recent Messages"
        case .about: return "About OpenRCT2"
        case .objectLoadError: return "Object Load Error"
        case .shortcutKeys: return "Shortcut Keys"
        case .customCurrency: return "Custom Currency"
        case .debugPaint: return "Debug Paint"
        case .transparency: return "Transparency Options"
        case .viewClipping: return "View Clipping"
        case .assetPacks: return "Asset Packs"
        case .changelog:
            switch arg {
            case 1: return "Contributors"
            case 2: return "New Version"
            default: return "Changelog"
            }
        case .progress: return "Progress"
        case .networkStatus: return "Network"
        case .glassStyleLab: return "Glass Style Lab"
        case .uiLab: return "UI Lab"
        }
    }
}

/// One panel to show. `arg`, `text` and `detail` carry the per-kind payload
/// (campaign type, changelog personality, object-load path and rows, caption).
struct ChromePanelRequest: Identifiable {
    let id = UUID()
    let kind: ChromePanelKind
    var arg: Int32 = 0
    var text: String = ""
    var detail: String = ""

    var title: String { kind.title(arg: arg) }
}

/// A native alert: confirm (up to three buttons) or a single text field.
/// Answered exactly once; a dismissal without a choice answers -1.
@MainActor
final class ChromePromptRequest: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let buttons: [String]
    let isTextInput: Bool
    let initialText: String
    let maxLength: Int
    private var onAnswer: ((Int32, String) -> Void)?

    init(
        title: String,
        message: String,
        buttons: [String],
        isTextInput: Bool = false,
        initialText: String = "",
        maxLength: Int = 0,
        onAnswer: @escaping (Int32, String) -> Void
    ) {
        self.title = title
        self.message = message
        self.buttons = buttons
        self.isTextInput = isTextInput
        self.initialText = initialText
        self.maxLength = maxLength
        self.onAnswer = onAnswer
    }

    var isAnswered: Bool { onAnswer == nil }

    func answer(_ choice: Int32, text: String = "") {
        guard let onAnswer else { return }
        self.onAnswer = nil
        onAnswer(choice, text)
    }
}

/// Caption and counts for the progress / network status surfaces.
@MainActor
@Observable
final class ChromeProgressModel {
    var caption: String = ""
    var current: UInt32 = 0
    var total: UInt32 = 0
}

// MARK: - Presenter

/// How a platform shows the shared panels. The Mac hosts each view in a
/// Liquid Glass NSPanel; iPhone/iPad present sheets and an overlay from the
/// single full-scene park chrome root.
@MainActor
protocol ChromePanelPresenting: AnyObject {
    func present(_ request: ChromePanelRequest) -> Bool
    func updateProgress(_ kind: ChromePanelKind, current: UInt32, total: UInt32)
    func close(_ kind: ChromePanelKind)
    func presentPrompt(_ prompt: ChromePromptRequest) -> Bool
    /// Whether a keyboard chord can be recorded (not on touch).
    var canChangeShortcuts: Bool { get }
    func changeShortcut(id: String)
}

@MainActor
enum ChromePanels {
    /// Registered by the platform chrome when it attaches.
    static var presenter: (any ChromePanelPresenting)?

    /// A confirm alert raised by a panel itself (e.g. Reset All shortcuts).
    static func confirm(
        title: String, message: String, confirmTitle: String, onConfirm: @escaping () -> Void
    ) {
        let prompt = ChromePromptRequest(
            title: title, message: message, buttons: [confirmTitle, "Cancel"]
        ) { choice, _ in
            if choice == 0 {
                onConfirm()
            }
        }
        if presenter?.presentPrompt(prompt) != true {
            prompt.answer(-1)
        }
    }
}

extension Notification.Name {
    /// Posted when an Options toggle changes (the Mac glass HUD reloads).
    static let openRCT2ChromePrefsDidChange = Notification.Name("openRCT2MacChromePrefsDidChange")
}

// MARK: - C entry points called by the shared C++ core

private func chromeString(_ pointer: UnsafePointer<CChar>?) -> String {
    pointer.map { String(cString: $0) } ?? ""
}

@_cdecl("OpenRCT2ChromePanelShow")
func OpenRCT2ChromePanelShow(
    _ kind: Int32,
    _ arg: Int32,
    _ text: UnsafePointer<CChar>?,
    _ detail: UnsafePointer<CChar>?
) -> Bool {
    guard Thread.isMainThread, let panelKind = ChromePanelKind(rawValue: kind) else {
        fputs("[OpenRCT2Chrome] panel \(kind) refused: off main thread or unknown kind\n", stderr)
        return false
    }
    let request = ChromePanelRequest(kind: panelKind, arg: arg, text: chromeString(text), detail: chromeString(detail))
    return MainActor.assumeIsolated {
        guard let presenter = ChromePanels.presenter else {
            fputs("[OpenRCT2Chrome] panel \(kind) refused: no presenter registered\n", stderr)
            return false
        }
        return presenter.present(request)
    }
}

@_cdecl("OpenRCT2ChromePanelProgress")
func OpenRCT2ChromePanelProgress(_ kind: Int32, _ current: UInt32, _ total: UInt32) {
    guard Thread.isMainThread, let panelKind = ChromePanelKind(rawValue: kind) else {
        return
    }
    MainActor.assumeIsolated {
        ChromePanels.presenter?.updateProgress(panelKind, current: current, total: total)
    }
}

@_cdecl("OpenRCT2ChromePanelClose")
func OpenRCT2ChromePanelClose(_ kind: Int32) {
    guard Thread.isMainThread, let panelKind = ChromePanelKind(rawValue: kind) else {
        return
    }
    MainActor.assumeIsolated {
        ChromePanels.presenter?.close(panelKind)
    }
}

@_cdecl("OpenRCT2ChromePromptShow")
func OpenRCT2ChromePromptShow(
    _ promptId: Int32,
    _ isTextInput: Bool,
    _ title: UnsafePointer<CChar>?,
    _ message: UnsafePointer<CChar>?,
    _ button0: UnsafePointer<CChar>?,
    _ button1: UnsafePointer<CChar>?,
    _ button2: UnsafePointer<CChar>?,
    _ initial: UnsafePointer<CChar>?,
    _ maxLength: Int32
) -> Bool {
    guard Thread.isMainThread else {
        return false
    }
    let buttons = [button0, button1, button2].compactMap { $0.map { String(cString: $0) } }
    let titleText = chromeString(title)
    let messageText = chromeString(message)
    let initialText = chromeString(initial)
    return MainActor.assumeIsolated {
        let prompt = ChromePromptRequest(
            title: titleText,
            message: messageText,
            buttons: buttons.isEmpty ? ["OK"] : buttons,
            isTextInput: isTextInput,
            initialText: initialText,
            maxLength: Int(maxLength)
        ) { choice, text in
            text.withCString { OpenRCT2ChromePromptResolve(promptId, choice, $0) }
        }
        return ChromePanels.presenter?.presentPrompt(prompt) ?? false
    }
}

// MARK: - C bridges into the shared C++ core

/// Reads a C string from a bridge that fills a caller buffer.
func chromeReadString(capacity: Int = 256, _ fill: (UnsafeMutablePointer<CChar>, Int) -> Void) -> String {
    var buffer = [CChar](repeating: 0, count: capacity)
    buffer.withUnsafeMutableBufferPointer { pointer in
        if let base = pointer.baseAddress {
            fill(base, pointer.count)
        }
    }
    return String(cString: buffer)
}

@_silgen_name("OpenRCT2ChromePromptResolve")
func OpenRCT2ChromePromptResolve(_ promptId: Int32, _ choice: Int32, _ text: UnsafePointer<CChar>?)
@_silgen_name("OpenRCT2ChromeVersionString")
func OpenRCT2ChromeVersionString(_ out: UnsafeMutablePointer<CChar>, _ outLen: Int)

@_silgen_name("OpenRCT2ChromeConfigGetBool")
func OpenRCT2ChromeConfigGetBool(_ key: Int32) -> Bool
@_silgen_name("OpenRCT2ChromeConfigSetBool")
func OpenRCT2ChromeConfigSetBool(_ key: Int32, _ value: Bool)
@_silgen_name("OpenRCT2ChromeConfigSave")
func OpenRCT2ChromeConfigSave()

@_silgen_name("OpenRCT2ChromeOptionVisible")
func OpenRCT2ChromeOptionVisible(_ key: Int32) -> Bool
@_silgen_name("OpenRCT2ChromeOptionEnabled")
func OpenRCT2ChromeOptionEnabled(_ key: Int32) -> Bool
@_silgen_name("OpenRCT2ChromeOptionGet")
func OpenRCT2ChromeOptionGet(_ key: Int32) -> Int32
@_silgen_name("OpenRCT2ChromeOptionSet")
func OpenRCT2ChromeOptionSet(_ key: Int32, _ value: Int32)
@_silgen_name("OpenRCT2ChromeOptionChoiceCount")
func OpenRCT2ChromeOptionChoiceCount(_ key: Int32) -> Int32
@_silgen_name("OpenRCT2ChromeOptionChoiceName")
func OpenRCT2ChromeOptionChoiceName(_ key: Int32, _ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeOptionGetText")
func OpenRCT2ChromeOptionGetText(_ key: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeOpenRelatedWindow")
func OpenRCT2ChromeOpenRelatedWindow(_ which: Int32)

@_silgen_name("OpenRCT2ChromeCheatGet")
func OpenRCT2ChromeCheatGet(_ type: Int32) -> Bool
@_silgen_name("OpenRCT2ChromeCheatToggle")
func OpenRCT2ChromeCheatToggle(_ type: Int32)
@_silgen_name("OpenRCT2ChromeCheatRun")
func OpenRCT2ChromeCheatRun(_ type: Int32, _ p1: Int64, _ p2: Int64)

@_silgen_name("OpenRCT2ChromeThemeCount")
func OpenRCT2ChromeThemeCount() -> Int32
@_silgen_name("OpenRCT2ChromeThemeGetName")
func OpenRCT2ChromeThemeGetName(_ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeThemeGetActive")
func OpenRCT2ChromeThemeGetActive() -> Int32
@_silgen_name("OpenRCT2ChromeThemeSetActive")
func OpenRCT2ChromeThemeSetActive(_ index: Int32)
@_silgen_name("OpenRCT2ChromeThemeGetFlags")
func OpenRCT2ChromeThemeGetFlags() -> UInt8
@_silgen_name("OpenRCT2ChromeThemeToggleFlag")
func OpenRCT2ChromeThemeToggleFlag(_ flag: UInt8)

@_silgen_name("OpenRCT2ChromeCampaignRideCount")
func OpenRCT2ChromeCampaignRideCount(_ type: Int16) -> Int32
@_silgen_name("OpenRCT2ChromeCampaignRideName")
func OpenRCT2ChromeCampaignRideName(_ type: Int16, _ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeCampaignStart")
func OpenRCT2ChromeCampaignStart(_ type: Int16, _ rideIndex: Int32, _ weeks: Int32)

@_silgen_name("OpenRCT2ChromeNewsRefresh")
func OpenRCT2ChromeNewsRefresh()
@_silgen_name("OpenRCT2ChromeNewsCount")
func OpenRCT2ChromeNewsCount() -> Int32
@_silgen_name("OpenRCT2ChromeNewsGetDate")
func OpenRCT2ChromeNewsGetDate(_ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeNewsGetText")
func OpenRCT2ChromeNewsGetText(_ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeNewsHasSubject")
func OpenRCT2ChromeNewsHasSubject(_ index: Int32) -> Bool
@_silgen_name("OpenRCT2ChromeNewsHasLocation")
func OpenRCT2ChromeNewsHasLocation(_ index: Int32) -> Bool
@_silgen_name("OpenRCT2ChromeNewsOpenSubject")
func OpenRCT2ChromeNewsOpenSubject(_ index: Int32)
@_silgen_name("OpenRCT2ChromeNewsLocate")
func OpenRCT2ChromeNewsLocate(_ index: Int32)

@_silgen_name("OpenRCT2ChromeDebugPaintGet")
func OpenRCT2ChromeDebugPaintGet(_ flag: Int32) -> Bool
@_silgen_name("OpenRCT2ChromeDebugPaintSet")
func OpenRCT2ChromeDebugPaintSet(_ flag: Int32, _ value: Bool)
@_silgen_name("OpenRCT2ChromeTransparencyGet")
func OpenRCT2ChromeTransparencyGet() -> UInt32
@_silgen_name("OpenRCT2ChromeTransparencyToggle")
func OpenRCT2ChromeTransparencyToggle(_ flag: UInt32)

@_silgen_name("OpenRCT2ChromeCustomCurrencyGetRate")
func OpenRCT2ChromeCustomCurrencyGetRate() -> Int32
@_silgen_name("OpenRCT2ChromeCustomCurrencySetRate")
func OpenRCT2ChromeCustomCurrencySetRate(_ rate: Int32)
@_silgen_name("OpenRCT2ChromeCustomCurrencyGetSymbol")
func OpenRCT2ChromeCustomCurrencyGetSymbol(_ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeCustomCurrencySetSymbol")
func OpenRCT2ChromeCustomCurrencySetSymbol(_ symbol: UnsafePointer<CChar>?)
@_silgen_name("OpenRCT2ChromeCustomCurrencyGetAffix")
func OpenRCT2ChromeCustomCurrencyGetAffix() -> Int32
@_silgen_name("OpenRCT2ChromeCustomCurrencySetAffix")
func OpenRCT2ChromeCustomCurrencySetAffix(_ affix: Int32)

@_silgen_name("OpenRCT2ChromeChangelogGetText")
func OpenRCT2ChromeChangelogGetText(_ personality: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int) -> Bool

@_silgen_name("OpenRCT2ChromeViewClippingGetEnabled")
func OpenRCT2ChromeViewClippingGetEnabled() -> Bool
@_silgen_name("OpenRCT2ChromeViewClippingSetEnabled")
func OpenRCT2ChromeViewClippingSetEnabled(_ enabled: Bool)
@_silgen_name("OpenRCT2ChromeViewClippingGetSeeThrough")
func OpenRCT2ChromeViewClippingGetSeeThrough() -> Bool
@_silgen_name("OpenRCT2ChromeViewClippingSetSeeThrough")
func OpenRCT2ChromeViewClippingSetSeeThrough(_ enabled: Bool)
@_silgen_name("OpenRCT2ChromeViewClippingGetHeight")
func OpenRCT2ChromeViewClippingGetHeight() -> Int32
@_silgen_name("OpenRCT2ChromeViewClippingSetHeight")
func OpenRCT2ChromeViewClippingSetHeight(_ height: Int32)
@_silgen_name("OpenRCT2ChromeViewClippingClearSelection")
func OpenRCT2ChromeViewClippingClearSelection()

@_silgen_name("OpenRCT2ChromeAssetPackCount")
func OpenRCT2ChromeAssetPackCount() -> Int32
@_silgen_name("OpenRCT2ChromeAssetPackGetName")
func OpenRCT2ChromeAssetPackGetName(_ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeAssetPackGetEnabled")
func OpenRCT2ChromeAssetPackGetEnabled(_ index: Int32) -> Bool
@_silgen_name("OpenRCT2ChromeAssetPackSetEnabled")
func OpenRCT2ChromeAssetPackSetEnabled(_ index: Int32, _ enabled: Bool)
@_silgen_name("OpenRCT2ChromeAssetPackMove")
func OpenRCT2ChromeAssetPackMove(_ index: Int32, _ direction: Int32)
@_silgen_name("OpenRCT2ChromeAssetPackApply")
func OpenRCT2ChromeAssetPackApply()

@_silgen_name("OpenRCT2ChromeShortcutCount")
func OpenRCT2ChromeShortcutCount() -> Int32
@_silgen_name("OpenRCT2ChromeShortcutGetId")
func OpenRCT2ChromeShortcutGetId(_ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeShortcutGetName")
func OpenRCT2ChromeShortcutGetName(_ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeShortcutGetChord")
func OpenRCT2ChromeShortcutGetChord(_ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2ChromeShortcutRemove")
func OpenRCT2ChromeShortcutRemove(_ id: UnsafePointer<CChar>?)
@_silgen_name("OpenRCT2ChromeShortcutResetAll")
func OpenRCT2ChromeShortcutResetAll()
@_silgen_name("OpenRCT2ChromeShortcutApplyChord")
func OpenRCT2ChromeShortcutApplyChord(_ id: UnsafePointer<CChar>?, _ chord: UnsafePointer<CChar>?)
