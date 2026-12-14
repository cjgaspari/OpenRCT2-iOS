/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Title-shell browsers: scenario select + load / save game. The views are the
 * shared ChromeKit browsers (ScenarioPickerBrowser / LoadSaveBrowser); this
 * file adapts the Mac's pull-style C API into the shared models and hosts
 * them in MacGlassPanelHost glass panels (title in the titlebar, Close =
 * traffic lights).
 *****************************************************************************/

import AppKit
import SwiftUI

// MARK: - C bridges

@_silgen_name("OpenRCT2MacNativeScenarioTabCount")
func OpenRCT2MacNativeScenarioTabCount() -> Int32
@_silgen_name("OpenRCT2MacNativeScenarioTabVisible")
func OpenRCT2MacNativeScenarioTabVisible(_ tab: Int32) -> Bool
@_silgen_name("OpenRCT2MacNativeScenarioTabName")
func OpenRCT2MacNativeScenarioTabName(_ tab: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2MacNativeScenarioGetActiveTab")
func OpenRCT2MacNativeScenarioGetActiveTab() -> Int32
@_silgen_name("OpenRCT2MacNativeScenarioSetActiveTab")
func OpenRCT2MacNativeScenarioSetActiveTab(_ tab: Int32)
@_silgen_name("OpenRCT2MacNativeScenarioRowCount")
func OpenRCT2MacNativeScenarioRowCount() -> Int32
@_silgen_name("OpenRCT2MacNativeScenarioRowKind")
func OpenRCT2MacNativeScenarioRowKind(_ row: Int32) -> Int32
@_silgen_name("OpenRCT2MacNativeScenarioRowName")
func OpenRCT2MacNativeScenarioRowName(_ row: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2MacNativeScenarioRowDetails")
func OpenRCT2MacNativeScenarioRowDetails(_ row: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2MacNativeScenarioRowLocked")
func OpenRCT2MacNativeScenarioRowLocked(_ row: Int32) -> Bool
@_silgen_name("OpenRCT2MacNativeScenarioSelectRow")
func OpenRCT2MacNativeScenarioSelectRow(_ row: Int32) -> Bool
@_silgen_name("OpenRCT2MacNativeScenarioRequestPreview")
func OpenRCT2MacNativeScenarioRequestPreview(_ row: Int32)

@_silgen_name("OpenRCT2MacNativeSaveFileCount")
func OpenRCT2MacNativeSaveFileCount() -> Int32
@_silgen_name("OpenRCT2MacNativeSaveFileGetName")
func OpenRCT2MacNativeSaveFileGetName(_ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2MacNativeSaveFileGetDate")
func OpenRCT2MacNativeSaveFileGetDate(_ index: Int32, _ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2MacNativeSaveFileLoad")
func OpenRCT2MacNativeSaveFileLoad(_ index: Int32) -> Bool
@_silgen_name("OpenRCT2MacNativeSaveFileRefresh")
func OpenRCT2MacNativeSaveFileRefresh()
@_silgen_name("OpenRCT2MacNativeSaveFileGetDefaultName")
func OpenRCT2MacNativeSaveFileGetDefaultName(_ out: UnsafeMutablePointer<CChar>, _ outLen: Int)
@_silgen_name("OpenRCT2MacNativeSaveFileSave")
func OpenRCT2MacNativeSaveFileSave(_ name: UnsafePointer<CChar>) -> Bool
@_silgen_name("OpenRCT2MacNativeSaveFileSaveIndex")
func OpenRCT2MacNativeSaveFileSaveIndex(_ index: Int32) -> Bool

// MARK: - C string helper

private func macNativeString(
    capacity: Int,
    _ fill: (UnsafeMutablePointer<CChar>, Int) -> Void
) -> String {
    var buffer = [CChar](repeating: 0, count: capacity)
    buffer.withUnsafeMutableBufferPointer { pointer in
        fill(pointer.baseAddress!, pointer.count)
    }
    return String(cString: buffer)
}

// MARK: - Scenario select (3.20 / title)

/// Feeds the shared `ScenarioPickerModel` from the Mac scenario C API. The Mac
/// engine lists one tab (source) at a time, so the snapshot carries only the
/// active tab's scenarios and is rebuilt when the source changes. Scenario
/// ids are the engine's row indices for the active tab.
enum MacScenarioSelectPanel {
    @MainActor private static var panel: NSPanel?
    @MainActor private(set) static var model: ScenarioPickerModel?

    @MainActor
    static func show() -> Bool {
        if let panel, panel.isVisible {
            panel.makeKeyAndOrderFront(nil)
            return true
        }
        let model = ScenarioPickerModel()
        model.onAction = { code, extra in
            MainActor.assumeIsolated {
                handle(code: code, extra: extra)
            }
        }
        self.model = model
        panel = MacGlassPanelHost.present(
            title: "Select Scenario",
            size: NSSize(width: 760, height: 460),
            minSize: NSSize(width: 560, height: 360),
            root: ScenarioPickerBrowser(model: model)
        )
        model.present(snapshot: makeSnapshot())
        return true
    }

    @MainActor
    private static func close() {
        panel?.close()
        panel = nil
        model = nil
    }

    @MainActor
    private static func handle(code: Int32, extra: Int32) {
        guard let model, let action = ChromeAction(rawValue: code) else {
            return
        }
        switch action {
        case .scenarioSource:
            OpenRCT2MacNativeScenarioSetActiveTab(extra)
            model.updateScenarios(makeSnapshot())
        case .scenarioPreview:
            OpenRCT2MacNativeScenarioRequestPreview(extra)
        case .scenarioStart:
            if OpenRCT2MacNativeScenarioSelectRow(extra) {
                close()
            } else {
                model.isStarting = false
            }
        case .scenarioCancel:
            close()
        default:
            break
        }
    }

    @MainActor
    private static func makeSnapshot() -> ScenarioPickerSnapshot {
        let activeTab = OpenRCT2MacNativeScenarioGetActiveTab()
        var scenarios: [ScenarioPickerScenario] = []
        var categoryID: Int32 = -1
        var categoryTitle = ""
        var hasCategories = false
        for row in 0..<OpenRCT2MacNativeScenarioRowCount() {
            let name = macNativeString(capacity: 256) { OpenRCT2MacNativeScenarioRowName(row, $0, $1) }
            if OpenRCT2MacNativeScenarioRowKind(row) == 0 {
                categoryID = row
                categoryTitle = name
                hasCategories = true
                continue
            }
            let details = macNativeString(capacity: 512) { OpenRCT2MacNativeScenarioRowDetails(row, $0, $1) }
            scenarios.append(ScenarioPickerScenario(
                id: row,
                sourceID: activeTab,
                categoryID: categoryID,
                categoryTitle: categoryTitle,
                title: name,
                details: details,
                objective: "",
                isLocked: OpenRCT2MacNativeScenarioRowLocked(row),
                completedBy: nil,
                companyValue: nil,
                debugPath: nil
            ))
        }

        var sources: [ScenarioPickerSource] = []
        for tab in 0..<OpenRCT2MacNativeScenarioTabCount() where OpenRCT2MacNativeScenarioTabVisible(tab) {
            let name = macNativeString(capacity: 128) { OpenRCT2MacNativeScenarioTabName(tab, $0, $1) }
            let isActive = tab == activeTab
            sources.append(ScenarioPickerSource(
                id: tab,
                title: name,
                shortTitle: name,
                scenarioCount: isActive ? scenarios.count : 0,
                showsCategories: isActive && hasCategories
            ))
        }

        return ScenarioPickerSnapshot(
            title: "Select Scenario",
            lockedTitle: "Scenario Locked",
            lockedMessage: "Complete earlier scenarios to unlock this scenario.",
            selectedSourceID: activeTab,
            sources: sources,
            scenarios: scenarios
        )
    }
}

@_cdecl("OpenRCT2MacNativeScenarioPreviewLoading")
func OpenRCT2MacNativeScenarioPreviewLoading(_ row: Int32) {
    MainActor.assumeIsolated {
        MacScenarioSelectPanel.model?.setPreviewLoading(scenarioID: row, loading: true)
    }
}

@_cdecl("OpenRCT2MacNativeScenarioPreviewReady")
func OpenRCT2MacNativeScenarioPreviewReady(
    _ row: Int32,
    _ rgba: UnsafePointer<UInt8>?,
    _ width: Int32,
    _ height: Int32
) {
    MainActor.assumeIsolated {
        MacScenarioSelectPanel.model?.setPreview(scenarioID: row, rgba: rgba, width: width, height: height)
    }
}

@_cdecl("OpenRCT2MacNativeScenarioSelectShow")
func OpenRCT2MacNativeScenarioSelectShow() -> Bool {
    MainActor.assumeIsolated { MacScenarioSelectPanel.show() }
}

// MARK: - Load / Save park (3.18)

/// Feeds the shared `LoadSaveModel` from the Mac save-file C API. File ids are
/// the engine's save-file indices.
@MainActor
private final class MacParkFilePanel {
    private var panel: NSPanel?
    private var model: LoadSaveModel?
    private let isSave: Bool

    init(isSave: Bool) {
        self.isSave = isSave
    }

    func show() -> Bool {
        OpenRCT2MacNativeSaveFileRefresh()
        if let panel, panel.isVisible {
            model?.updateFiles(makeSnapshot())
            panel.makeKeyAndOrderFront(nil)
            return true
        }
        let model = LoadSaveModel()
        model.onAction = { [weak self] code, extra in
            MainActor.assumeIsolated {
                self?.handle(code: code, extra: extra)
            }
        }
        model.onRefresh = { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                OpenRCT2MacNativeSaveFileRefresh()
                self.model?.updateFiles(self.makeSnapshot())
            }
        }
        model.present(snapshot: makeSnapshot())
        self.model = model
        panel = MacGlassPanelHost.present(
            title: isSave ? "Save Game" : "Load Saved Game",
            size: NSSize(width: 560, height: isSave ? 420 : 400),
            minSize: NSSize(width: 420, height: isSave ? 300 : 280),
            root: LoadSaveBrowser(model: model)
        )
        return true
    }

    private func close() {
        panel?.close()
        panel = nil
        model = nil
    }

    private func handle(code: Int32, extra: Int32) {
        guard let model, let action = ChromeAction(rawValue: code) else {
            return
        }
        switch action {
        case .loadSaveSelect:
            let done = isSave ? OpenRCT2MacNativeSaveFileSaveIndex(extra) : OpenRCT2MacNativeSaveFileLoad(extra)
            if done {
                close()
            }
        case .loadSaveCommit:
            let name = model.trimmedSaveName
            guard !name.isEmpty else { return }
            if name.withCString({ OpenRCT2MacNativeSaveFileSave($0) }) {
                close()
            }
        case .loadSaveCancel:
            close()
        default:
            break
        }
    }

    private func makeSnapshot() -> LoadSaveSnapshot {
        let files = (0..<OpenRCT2MacNativeSaveFileCount()).map { index in
            LoadSaveFile(
                id: index,
                name: macNativeString(capacity: 256) { OpenRCT2MacNativeSaveFileGetName(index, $0, $1) },
                detail: macNativeString(capacity: 128) { OpenRCT2MacNativeSaveFileGetDate(index, $0, $1) },
                isLoaded: false
            )
        }
        return LoadSaveSnapshot(
            isSave: isSave,
            title: isSave ? "Save Game" : "Load Saved Game",
            defaultName: isSave
                ? macNativeString(capacity: 256) { OpenRCT2MacNativeSaveFileGetDefaultName($0, $1) }
                : "",
            emptyMessage: "No saved games found.",
            files: files
        )
    }
}

enum MacLoadParkPanel {
    @MainActor private static let browser = MacParkFilePanel(isSave: false)

    @MainActor
    static func show() -> Bool {
        browser.show()
    }
}

enum MacSaveParkPanel {
    @MainActor private static let browser = MacParkFilePanel(isSave: true)

    @MainActor
    static func show() -> Bool {
        browser.show()
    }
}

@_cdecl("OpenRCT2MacNativeLoadParkShow")
func OpenRCT2MacNativeLoadParkShow() -> Bool {
    MainActor.assumeIsolated { MacLoadParkPanel.show() }
}

@_cdecl("OpenRCT2MacNativeSaveParkShow")
func OpenRCT2MacNativeSaveParkShow() -> Bool {
    MainActor.assumeIsolated { MacSaveParkPanel.show() }
}

// Compatibility alias used by earlier call sites / docs.
typealias MacGlassBrowserHost = MacGlassPanelHost
