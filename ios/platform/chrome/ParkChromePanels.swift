/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * iPhone/iPad host for the shared ChromeKit native panels. Panels open as
 * medium/large sheets in the compact list style of the Build sheet, prompts
 * as SwiftUI alerts that answer later, and progress / network status as a
 * non-blocking card. Everything hangs off the single ParkChromeRootView.
 *****************************************************************************/

import SwiftUI

@MainActor
@Observable
final class ParkChromePanelCenter: ChromePanelPresenting {
    /// The open panel sheet, if any.
    var sheet: ChromePanelRequest?
    /// The open alert, if any. Shown over the sheet when one is open.
    var prompt: ChromePromptRequest?
    /// The progress / network status card, if any.
    var status: ChromePanelRequest?
    let progress = ChromeProgressModel()

    /// The session shows the chrome container while anything is presented.
    @ObservationIgnored var onPresentationChanged: (() -> Void)?

    var isPresenting: Bool { sheet != nil || prompt != nil || status != nil }

    func present(_ request: ChromePanelRequest) -> Bool {
        if request.kind.isStatus {
            progress.caption = request.text
            progress.current = 0
            progress.total = 0
            status = request
        } else {
            sheet = request
        }
        onPresentationChanged?()
        return true
    }

    func updateProgress(_ kind: ChromePanelKind, current: UInt32, total: UInt32) {
        guard status?.kind == kind else { return }
        progress.current = current
        progress.total = total
    }

    func close(_ kind: ChromePanelKind) {
        if status?.kind == kind {
            status = nil
        }
        if sheet?.kind == kind {
            sheet = nil
        }
        onPresentationChanged?()
    }

    func presentPrompt(_ prompt: ChromePromptRequest) -> Bool {
        // One alert at a time: an older unanswered prompt counts as dismissed.
        self.prompt?.answer(-1)
        self.prompt = prompt
        onPresentationChanged?()
        return true
    }

    func answerPrompt(_ choice: Int32, text: String = "") {
        let current = prompt
        prompt = nil
        current?.answer(choice, text: text)
        onPresentationChanged?()
    }

    func sheetDismissed() {
        onPresentationChanged?()
    }

    func optionsInterfaceRows() -> AnyView? { nil }

    var canChangeShortcuts: Bool { false }

    func changeShortcut(id: String) {}
}

/// Inert anchor in the park chrome root: presents the panel sheet and, when
/// no sheet is open, the prompt alert.
struct ParkChromePanelAnchor: View {
    @Bindable var center: ParkChromePanelCenter

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .sheet(item: $center.sheet, onDismiss: center.sheetDismissed) { request in
                ParkChromePanelSheet(request: request, center: center)
            }
            .modifier(ParkChromePromptAlert(center: center, isActive: center.sheet == nil))
    }
}

/// The progress / network status card: non-blocking, never takes touches.
struct ParkChromeStatusOverlay: View {
    var center: ParkChromePanelCenter

    var body: some View {
        if center.status != nil {
            ChromeProgressPanel(model: center.progress)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 360)
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .allowsHitTesting(false)
                .accessibilityIdentifier("openrct2.touch.panelStatus")
        }
    }
}

/// A shared panel view in the compact Build-sheet style: inline title, Close,
/// medium/large detents.
private struct ParkChromePanelSheet: View {
    let request: ChromePanelRequest
    var center: ParkChromePanelCenter

    var body: some View {
        NavigationStack {
            ChromePanelContent(request: request)
                .navigationTitle(request.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") {
                            center.close(request.kind)
                        }
                    }
                }
        }
        .modifier(ParkChromePromptAlert(center: center, isActive: true))
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationContentInteraction(.scrolls)
        .presentationSizing(.page)
        .accessibilityIdentifier("openrct2.touch.panel.\(request.kind.rawValue)")
    }
}

/// SwiftUI alert for a shared prompt (confirm or text field). The answer goes
/// back to the C++ core, which runs it on the game loop.
private struct ParkChromePromptAlert: ViewModifier {
    var center: ParkChromePanelCenter
    let isActive: Bool
    @State private var text = ""

    func body(content: Content) -> some View {
        content
            .alert(
                center.prompt?.title ?? "",
                isPresented: Binding(
                    get: { isActive && center.prompt != nil },
                    set: { presented in
                        // Dismissed without a button: count it as cancelled.
                        if !presented, isActive, center.prompt != nil {
                            center.answerPrompt(-1)
                        }
                    }
                ),
                presenting: center.prompt
            ) { prompt in
                if prompt.isTextInput {
                    TextField(prompt.title, text: $text)
                    Button("OK") { center.answerPrompt(0, text: text) }
                    Button("Cancel", role: .cancel) { center.answerPrompt(1) }
                } else {
                    ForEach(Array(prompt.buttons.enumerated()), id: \.offset) { index, title in
                        Button(title, role: Self.role(for: title)) {
                            center.answerPrompt(Int32(index))
                        }
                    }
                }
            } message: { prompt in
                if !prompt.message.isEmpty {
                    Text(prompt.message)
                }
            }
            .onChange(of: center.prompt?.id, initial: true) {
                text = center.prompt?.initialText ?? ""
            }
    }

    private static func role(for title: String) -> ButtonRole? {
        switch title {
        case "Cancel": return .cancel
        case "Delete", "Demolish", "Overwrite", "Reset": return .destructive
        default: return nil
        }
    }
}
