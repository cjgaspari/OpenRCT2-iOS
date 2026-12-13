/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI
import UIKit

final class ParkChromeSession: NSObject {
    let model = ParkChromeModel()
    let scenarioModel = ScenarioPickerModel()
    let loadSaveModel = LoadSaveModel()
    /// Shared ChromeKit native panels (Options, Cheats, messages, prompts, ...).
    /// The chrome is created and driven on the main thread (the SDL game loop
    /// runs there too).
    let panelCenter: ParkChromePanelCenter = MainActor.assumeIsolated { ParkChromePanelCenter() }
    let layoutContext = ParkChromeLayoutContext()
    private let onAction: @convention(c) (Int32, Int32) -> Void
    /// One pass-through host for the whole park chrome: status, pause/speed,
    /// View/rotate, Build, and the sheet anchors.
    private var host: ParkChromeHostingController<ParkChromeRootView>?
    private var container: ParkChromePassThroughView?

    init(onAction: @escaping @convention(c) (Int32, Int32) -> Void) {
        self.onAction = onAction
        super.init()
        // Desktop chrome toolbar sprites (OpenRCT2 g2 icons), staged into the bundle.
        ChromeToolbarIconStore.cleanedSpriteDirectory = Bundle.main.resourceURL?
            .appendingPathComponent("ToolbarSprites", isDirectory: true)
        model.onAction = { [weak self] code, extra in
            self?.onAction(code, extra)
        }
        scenarioModel.onAction = { [weak self] code, extra in
            self?.onAction(code, extra)
        }
        model.onChromeLayoutChanged = { [weak self] in
            DispatchQueue.main.async {
                self?.container?.setNeedsLayout()
            }
        }
        scenarioModel.onPresentationChanged = { [weak self] in
            DispatchQueue.main.async {
                self?.applyVisibility()
                self?.bringToFront()
            }
        }
        loadSaveModel.onAction = { [weak self] code, extra in
            self?.onAction(code, extra)
        }
        loadSaveModel.onPresentationChanged = { [weak self] in
            DispatchQueue.main.async {
                self?.applyVisibility()
                self?.bringToFront()
            }
        }
        MainActor.assumeIsolated {
            panelCenter.onPresentationChanged = { [weak self] in
                self?.applyVisibility()
                self?.bringToFront()
            }
        }
    }

    func attach(to parent: UIView) {
        detach()

        let container = ParkChromePassThroughView(frame: parent.bounds)
        container.backgroundColor = .clear
        container.isOpaque = false
        container.translatesAutoresizingMaskIntoConstraints = false
        container.layoutContext = layoutContext
        container.swapBottomControls = { [weak self] in
            self?.model.swapBottomControls ?? false
        }
        parent.addSubview(container)
        pinEdges(of: container, to: parent)

        let host = ParkChromeHostingController(rootView: ParkChromeRootView(
            model: model,
            scenarioModel: scenarioModel,
            loadSaveModel: loadSaveModel,
            panelCenter: panelCenter,
            layout: layoutContext))
        let parentController = parent.owningViewController
        host.view.translatesAutoresizingMaskIntoConstraints = false
        if let parentController {
            parentController.addChild(host)
        }
        container.addSubview(host.view)
        pinEdges(of: host.view, to: container)
        if let parentController {
            host.didMove(toParent: parentController)
        }

        self.host = host
        self.container = container
        // Register here, not in init: attach() starts with detach(), which
        // unregisters this session's presenter.
        MainActor.assumeIsolated {
            ChromePanels.presenter = panelCenter
        }
        container.setNeedsLayout()
        applyVisibility()
        bringToFront()
    }

    func detach() {
        MainActor.assumeIsolated {
            if ChromePanels.presenter === panelCenter {
                ChromePanels.presenter = nil
            }
        }
        if let host {
            host.willMove(toParent: nil)
            host.view.removeFromSuperview()
            host.removeFromParent()
        }
        container?.removeFromSuperview()
        host = nil
        container = nil
    }

    private func pinEdges(of view: UIView, to parent: UIView) {
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            view.topAnchor.constraint(equalTo: parent.topAnchor),
            view.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
        ])
    }

    private func applyVisibility() {
        let panelsPresenting = MainActor.assumeIsolated { panelCenter.isPresenting }
        let visible = model.isParkOpen || model.isTitleStartupOpen || scenarioModel.isPresented || loadSaveModel.isPresented
            || panelsPresenting
        container?.isHidden = !visible
        container?.isUserInteractionEnabled = visible
    }

    func setParkOpen(_ open: Bool) {
        if !open {
            model.isShowingBuildTools = false
            model.isShowingViewTools = false
        }
        model.isParkOpen = open
        applyVisibility()
        if open {
            bringToFront()
        }
    }

    func setTitleStartupOpen(_ open: Bool) {
        model.isTitleStartupOpen = open
        container?.titleStartupInteractionEnabled = open
        applyVisibility()
        if open {
            bringToFront()
        }
    }

    func setState(paused: Bool, speed: UInt8, flags: UInt32) {
        if model.isPaused != paused {
            model.isPaused = paused
        }
        if model.speed != speed {
            model.speed = speed
        }
        if model.viewportFlags != flags {
            model.viewportFlags = flags
        }
    }

    func setStatus(
        cash: String, guests: String, rating: String, date: String, temperature: String?, weather: String?
    ) {
        model.setStatus(
            cash: cash, guests: guests, rating: rating, date: date, temperature: temperature, weather: weather)
    }

    func presentScenarioPicker(snapshotJSON: String) {
        scenarioModel.present(snapshotJSON: snapshotJSON)
        applyVisibility()
        bringToFront()
    }

    func presentLoadSave(snapshotJSON: String) {
        loadSaveModel.present(snapshotJSON: snapshotJSON)
        applyVisibility()
        bringToFront()
    }

    func dismissLoadSave() {
        loadSaveModel.dismissFromEngine()
        applyVisibility()
    }

    // Copies the SwiftUI model's pending save name into a C buffer for the
    // engine to read while it handles the queued save action.
    func copyPendingSaveName(into buffer: UnsafeMutablePointer<CChar>?, length: Int32) -> Bool {
        guard let buffer, length > 0 else {
            return false
        }
        return loadSaveModel.saveName.withCString { source -> Bool in
            let capacity = Int(length) - 1
            let count = min(strlen(source), capacity)
            if count > 0 {
                memcpy(buffer, source, count)
            }
            buffer[count] = 0
            return true
        }
    }

    func dismissScenarioPicker() {
        scenarioModel.dismissFromEngine()
        applyVisibility()
    }

    func setScenarioPreviewLoading(scenarioID: Int32, loading: Bool) {
        scenarioModel.setPreviewLoading(scenarioID: scenarioID, loading: loading)
    }

    func setScenarioPreview(
        scenarioID: Int32,
        rgba: UnsafePointer<UInt8>?,
        width: Int32,
        height: Int32
    ) {
        scenarioModel.setPreview(scenarioID: scenarioID, rgba: rgba, width: width, height: height)
    }

    func bringToFront() {
        guard let container else {
            return
        }
        container.superview?.bringSubviewToFront(container)
    }

}

private extension UIView {
    var owningViewController: UIViewController? {
        var responder: UIResponder? = self
        while let current = responder {
            if let controller = current as? UIViewController {
                return controller
            }
            responder = current.next
        }
        return window?.rootViewController
    }
}

