/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// Load / save park browser shared by the iPhone/iPad sheet and the Mac glass
/// panel, driven by `LoadSaveModel`. Layout follows the Mac design: the file
/// list, a name field when saving, and a footer with the count, an optional
/// Refresh, and the Load / Save button.
///
/// Touch: tapping a row loads it (or asks to overwrite it when saving).
/// Mac: click selects, double-click commits, the footer button commits.
struct LoadSaveBrowser: View {
    @Bindable var model: LoadSaveModel
    @FocusState private var nameFieldFocused: Bool
    @State private var overwriteTarget: LoadSaveFile?
    @State private var selectedFileID: Int32?
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        Group {
            #if os(iOS)
            NavigationStack {
                content
                    .navigationTitle(model.snapshot?.title ?? (model.isSave ? "Save Park" : "Load Park"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close", systemImage: "xmark") {
                                model.cancel()
                            }
                            .accessibilityIdentifier("openrct2.touch.loadsave.close")
                        }
                    }
            }
            .tint(.blue)
            #else
            content
            #endif
        }
        .onChange(of: model.presentationGeneration) {
            overwriteTarget = nil
            selectedFileID = nil
            nameFieldFocused = false
        }
        .alert("Overwrite Park?", isPresented: overwriteAlertPresented, presenting: overwriteTarget) { file in
            Button("Overwrite", role: .destructive) {
                model.overwrite(file)
            }
            Button("Cancel", role: .cancel) {}
        } message: { file in
            Text("“\(file.name)” already exists. Overwriting replaces the saved park.")
        }
    }

    private var labels: ChromeBrowserLabels {
        ChromeBrowserLabels(glass)
    }

    @ViewBuilder
    private var content: some View {
        if let snapshot = model.snapshot {
            VStack(spacing: 0) {
                fileList(snapshot)
                    .padding(4)
                    .chromeBrowserPlate()
                    .padding(.horizontal, ChromeBrowserMetrics.contentInset)
                    .padding(.top, ChromeBrowserMetrics.topInset)
                if snapshot.isSave {
                    nameField
                }
                footer(snapshot)
            }
        } else {
            ProgressView("Loading…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func fileList(_ snapshot: LoadSaveSnapshot) -> some View {
        // No List(selection:): avoids the hard system selection colour.
        List {
            ForEach(snapshot.files) { file in
                LoadSaveRow(file: file, labels: labels)
                    .chromeBrowserRow(selected: selectedFileID == file.id)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAddTraits(selectedFileID == file.id ? .isSelected : [])
                    .accessibilityIdentifier("openrct2.touch.loadsave.row.\(file.id)")
                    #if os(iOS)
                    .onTapGesture {
                        select(file)
                    }
                    .onTapGesture(count: 2) {
                        selectedFileID = file.id
                        commit(file)
                    }
                    #else
                    .onTapGesture(count: 2) {
                        selectedFileID = file.id
                        commit(file)
                    }
                    .onTapGesture(count: 1) {
                        select(file)
                    }
                    #endif
            }
        }
        .chromeBrowserList()
        .overlay {
            if snapshot.files.isEmpty {
                ContentUnavailableView(
                    snapshot.isSave ? "No Saved Parks" : "Nothing to Load",
                    systemImage: "tray",
                    description: Text(snapshot.emptyMessage)
                )
            }
        }
    }

    private var nameField: some View {
        HStack(spacing: 8) {
            Text("Name")
                .font(ChromeBrowserMetrics.rowDetailFont.weight(.medium))
                .foregroundStyle(labels.secondary)
            TextField("Park name", text: $model.saveName)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .frame(minHeight: glass.minimumHitTarget)
                #endif
                .focused($nameFieldFocused)
                .onSubmit(attemptSave)
                .accessibilityIdentifier("openrct2.touch.loadsave.name")
        }
        .padding(.horizontal, ChromeBrowserMetrics.contentInset + 4)
        .padding(.top, 8)
        .padding(.bottom, 2)
    }

    private func footer(_ snapshot: LoadSaveSnapshot) -> some View {
        HStack(spacing: 8) {
            Text(countLabel(snapshot.files.count))
                .font(ChromeBrowserMetrics.rowDetailFont)
                .foregroundStyle(labels.secondary)
            if model.onRefresh != nil {
                Button("Refresh", systemImage: "arrow.clockwise") {
                    model.refresh()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .controlSize(.small)
                .help("Refresh")
            }
            Spacer()
            if snapshot.isSave {
                Button(action: attemptSave) {
                    Label("Save", systemImage: "square.and.arrow.down.fill")
                }
                .buttonStyle(.glassProminent)
                .controlSize(ChromeBrowserMetrics.primaryControlSize)
                .disabled(model.trimmedSaveName.isEmpty)
                .accessibilityIdentifier("openrct2.touch.loadsave.save")
            } else {
                Button {
                    if let file = selectedFile(in: snapshot) {
                        commit(file)
                    }
                } label: {
                    Label("Load", systemImage: "folder.fill")
                }
                .buttonStyle(.glassProminent)
                .controlSize(ChromeBrowserMetrics.primaryControlSize)
                .disabled(selectedFile(in: snapshot) == nil)
                .accessibilityIdentifier("openrct2.touch.loadsave.load")
            }
        }
        .padding(.horizontal, ChromeBrowserMetrics.contentInset)
        .padding(.vertical, 8)
    }

    private func countLabel(_ count: Int) -> String {
        switch count {
        case 0:
            "No saved games found."
        case 1:
            "1 save"
        default:
            "\(count) saves"
        }
    }

    private func selectedFile(in snapshot: LoadSaveSnapshot) -> LoadSaveFile? {
        guard let selectedFileID else {
            return nil
        }
        return snapshot.files.first { $0.id == selectedFileID }
    }

    private func select(_ file: LoadSaveFile) {
        selectedFileID = file.id
        if model.isSave {
            model.saveName = file.name
        }
    }

    private func commit(_ file: LoadSaveFile) {
        if model.isSave {
            overwriteTarget = file
        } else {
            model.load(file)
        }
    }

    private func attemptSave() {
        guard !model.trimmedSaveName.isEmpty else {
            return
        }
        nameFieldFocused = false
        if let existing = model.existingFileForSaveName {
            overwriteTarget = existing
        } else {
            model.commitSave()
        }
    }

    private var overwriteAlertPresented: Binding<Bool> {
        Binding(
            get: { overwriteTarget != nil },
            set: { newValue in
                if !newValue {
                    overwriteTarget = nil
                }
            }
        )
    }
}

private struct LoadSaveRow: View {
    let file: LoadSaveFile
    let labels: ChromeBrowserLabels

    var body: some View {
        HStack(spacing: 8) {
            Text(file.name)
                .font(ChromeBrowserMetrics.rowTitleFont)
                .foregroundStyle(labels.primary)
                .lineLimit(1)
            Spacer(minLength: 8)
            if !file.detail.isEmpty {
                Text(file.detail)
                    .font(ChromeBrowserMetrics.rowDetailFont.monospacedDigit())
                    .foregroundStyle(labels.secondary)
                    .lineLimit(1)
            }
            if file.isLoaded {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .accessibilityLabel("Currently loaded")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
}
