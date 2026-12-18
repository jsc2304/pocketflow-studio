import AppKit
import BetterWisprCore
import SwiftUI

enum StudioPanel: String, Identifiable {
    case shortcuts, models, compare
    var id: String { rawValue }
}

struct StudioCommands: Commands {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    private func show(_ page: AppPage? = nil, panel: StudioPanel? = nil) {
        if let page { model.selectedPage = page }
        model.studioPanel = panel
        openWindow(id: "dashboard")
        NSApp.activate(ignoringOtherApps: true)
    }

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button(L10n.tr("Settings…")) { show(.settings) }
                .keyboardShortcut(",")
                .disabled(model.needsOnboarding)
        }
        CommandMenu("Go") {
            ForEach(Array(AppPage.destinations.enumerated()), id: \.element) { index, page in
                Button(page.title) { show(page) }
                    .disabled(model.needsOnboarding)
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))))
            }
            Divider()
            Button("Find…") { model.findRequest += 1 }
                .keyboardShortcut("f")
                .disabled(![.history, .settings, .models, .vocabulary, .meetings].contains(model.selectedPage))
            Button("Switch Model…") { show(panel: .models) }
                .keyboardShortcut("m", modifiers: [.command, .shift])
                .disabled(model.needsOnboarding)
            Button("Copy Latest Dictation") {
                model.copyLatestTranscript()
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(model.latestCopyableText == nil)
            Button(model.meetings.capturingID == nil ? "Start Meeting Notes" : "Stop Meeting") {
                if model.meetings.capturingID == nil { model.startNotetaker() } else { model.meetings.stop() }
            }
            .keyboardShortcut("n", modifiers: [.command, .shift])
            .disabled(model.needsOnboarding || model.isBusy && model.meetings.capturingID == nil)
        }
        CommandGroup(after: .help) {
            Button("Keyboard Shortcuts…") { show(panel: .shortcuts) }
                .keyboardShortcut("/", modifiers: .command, localization: .custom)
                .disabled(model.needsOnboarding)
        }
    }
}

extension AppPage {
    static var destinations: [AppPage] { sections.prefix(2).flatMap(\.pages) }
}

struct StudioPanelView: View {
    let panel: StudioPanel
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch panel {
            case .shortcuts:
                Text("Keyboard Shortcuts").font(.title2.bold())
                Grid(alignment: .leading, horizontalSpacing: 42, verticalSpacing: 7) {
                    ForEach(Array(AppPage.destinations.enumerated()), id: \.element) { index, page in
                        GridRow { Text(page.title); Text("⌘\(index + 1)") }
                    }
                    Divider()
                    GridRow { Text("Settings"); Text("⌘,") }
                    GridRow { Text("Find on searchable pages"); Text("⌘F") }
                    GridRow { Text("Copy latest dictation"); Text("⇧⌘C") }
                    GridRow { Text("Start or stop meeting notes"); Text("⇧⌘N") }
                    GridRow { Text("Switch model"); Text("⇧⌘M") }
                    GridRow { Text("Keyboard shortcuts"); Text("⌘/") }
                }
                Button("Configure Global Shortcuts…") {
                    dismiss()
                    model.selectedPage = .settings
                    model.settingsQuery = "shortcut"
                }
            case .models:
                Text("Switch Model").font(.title2.bold())
                ForEach(SpeechModel.catalog.filter { model.isModelInstalled($0) && !$0.isUnavailable(appleSpeechAvailable: model.appleSpeechAvailable) }) { item in
                    Button {
                        model.selectModel(item)
                        dismiss()
                    } label: {
                        HStack {
                            Text(item.localizedName)
                            Spacer()
                            if item.id == model.selectedModel.id { Image(systemName: "checkmark") }
                        }
                    }
                    .disabled(model.isBusy || model.isInstalling)
                }
                Button("All Models…") { dismiss(); model.selectedPage = .models }
            case .compare:
                ModelComparison(model: model)
            }
            HStack { Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.cancelAction) }
        }
        .padding(24)
        .frame(width: panel == .compare ? 720 : 440)
    }
}

struct PageSearch: View {
    let model: AppModel
    @Binding var query: String
    @FocusState private var focused: Bool
    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search \(model.selectedPage.title)", text: $query)
                .textFieldStyle(.plain)
                .focused($focused)
                .onChange(of: model.findRequest) { focused = true }
            if !query.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { query = "" }
                    .labelsHidden().buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }
}
