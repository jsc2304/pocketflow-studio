import BetterWisprCore
import SwiftUI
import UniformTypeIdentifiers

struct ModelComparison: View {
    let model: AppModel
    @State private var left = ""
    @State private var right = ""
    @State private var results = ["", ""]
    @State private var choosing = false
    @State private var task: Task<Void, Never>?
    @State private var provider: (any SpeechProvider)?
    private var choices: [SpeechModel] {
        SpeechModel.catalog.filter { $0.requiresModelDownload && model.isModelInstalled($0) }
    }

    var body: some View {
        Text("Compare Local Models").font(.title2.bold())
        Text("Choose one audio file. Both models run locally, one at a time. Times include loading. Results stay in this window.")
            .foregroundStyle(.secondary)
        HStack {
            ForEach(0..<2, id: \.self) { i in
                VStack {
                    Picker("Model \(i + 1)", selection: i == 0 ? $left : $right) {
                        Text("Choose a model").tag("")
                        ForEach(choices) { Text($0.localizedName).tag($0.id) }
                    }.disabled(task != nil)
                    ScrollView { Text(verbatim: results[i]).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                        .padding(10).frame(height: 230).background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        if choices.count < 2 { Text("Download two local speech models first.") }
        if let task {
            HStack { ProgressView().controlSize(.small); Button("Cancel Comparison") { task.cancel(); provider?.cancel() } }
        } else {
            Button("Choose Audio and Compare…") { choosing = true }
                .disabled(left == right || left.isEmpty || right.isEmpty || model.isBusy || model.isInstalling)
        }
        Color.clear.frame(height: 0)
            .fileImporter(isPresented: $choosing, allowedContentTypes: [.audio]) { result in
                do { compare(try result.get()) } catch { results = [error.localizedDescription, ""] }
            }
            .onAppear {
                left = choices.first?.id ?? ""
                right = choices.dropFirst().first?.id ?? ""
            }
            .onDisappear { task?.cancel(); provider?.cancel() }
    }

    private func compare(_ url: URL) {
        let language = model.settings.language == "auto" ? nil : model.settings.language
        let pair = [left, right].compactMap { id in choices.first { $0.id == id } }
        guard pair.count == 2, !model.isBusy else { return }
        results = ["Loading…", "Waiting…"]
        task = Task {
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access { url.stopAccessingSecurityScopedResource() }
                task = nil
            }
            for (i, item) in pair.enumerated() {
                if Task.isCancelled { results[i] = "Cancelled"; continue }
                let engine = item.makeProvider()
                provider = engine
                defer { engine.cancel(); provider = nil }
                let start = ContinuousClock.now
                do {
                    try await engine.prepare(model: item, download: false)
                    try Task.checkCancellation()
                    let text = try await engine.transcribe(audioURL: url, language: language, vocabulary: [])
                    try Task.checkCancellation()
                    results[i] = start.duration(to: .now).formatted(.units(allowed: [.seconds], fractionalPart: .show(length: 2))) + "\n\n" + text
                } catch { results[i] = Task.isCancelled ? "Cancelled" : error.localizedDescription }
            }
        }
    }
}

struct TranslationSheet: View {
    let model: AppModel
    let transcript: Transcript
    @Environment(\.dismiss) private var dismiss
    @State private var language = "en"
    @State private var result = ""
    @State private var failure = ""
    @State private var task: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Translate with Apple Intelligence").font(.headline)
            Text("On this Mac only. The original dictation stays unchanged.")
            ScrollView { Text(verbatim: transcript.text).textSelection(.enabled) }.frame(height: 100)
            Picker("Translate into", selection: $language) {
                ForEach(DictationTranslator.targetLanguages, id: \.self) { code in
                    Text(Locale.current.localizedString(forLanguageCode: code) ?? code).tag(code)
                }
            }.disabled(task != nil).onChange(of: language) { result = ""; failure = "" }
            ScrollView { Text(verbatim: failure.isEmpty ? result : failure).textSelection(.enabled) }.frame(height: 140)
            HStack {
                Button("Translate") {
                    var settings = AppSettings()
                    settings.notesSelection = .apple
                    result = ""; failure = ""
                    task = Task {
                        defer { task = nil }
                        do { result = try await DictationTranslator.translate(transcript.text, to: language, settings: settings) }
                        catch { failure = error.localizedDescription }
                    }
                }.disabled(task != nil)
                if task != nil { ProgressView().controlSize(.small) }
                Button("Copy Translation") { model.copyText(result) }.disabled(result.isEmpty)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }.padding(24).frame(width: 520).onDisappear { task?.cancel() }
    }
}

struct MicrophoneDiagnostics: View {
    let model: AppModel
    var body: some View {
        VStack(alignment: .leading) {
            let device = model.captureDevice ?? model.settings.microphone.flatMap { model.microphones.contains($0) ? $0 : nil } ?? model.automaticMicrophone
            Text(device?.name ?? "No microphone detected")
            if model.captureDevice != nil {
                ProgressView(value: Double(model.voiceLevels.value(at: .now))).accessibilityLabel("Input level")
            } else { Text("Signal level appears while dictating.").foregroundStyle(.secondary) }
            if !model.inputNotice.isEmpty { Text(model.inputNotice) }
        }.font(.callout).padding()
    }
}
