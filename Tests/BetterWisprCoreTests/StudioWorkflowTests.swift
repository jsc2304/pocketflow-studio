import CryptoKit
import Foundation
import Testing
@testable import BetterWispr
@testable import BetterWisprCore

@Test func signedModelCatalogRejectsTamperingRollbackAndOversizedData() throws {
    let signer = Curve25519.Signing.PrivateKey()
    let key = signer.publicKey.rawRepresentation
    let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "Resources/models.json")
    let data = try Data(contentsOf: file)
    let signature = try signer.signature(for: data)
    let envelope = try JSONEncoder().encode(ModelBulletin.Envelope(payload: data, signature: signature))
    let feed = try ModelBulletin.verify(envelope, key: key, minimumRevision: 1)
    #expect(feed.entries.contains { $0.id == "cohere-transcribe-2-nano" })
    let changed = try JSONEncoder().encode(ModelBulletin.Envelope(payload: data + Data([32]), signature: signature))
    #expect(throws: ModelBulletin.Failure.self) { try ModelBulletin.verify(changed, key: key, minimumRevision: 1) }
    #expect(throws: ModelBulletin.Failure.self) { try ModelBulletin.verify(envelope, key: key, minimumRevision: feed.revision + 1) }
    #expect(throws: ModelBulletin.Failure.self) {
        try ModelBulletin.verify(Data(count: 65537), key: key, minimumRevision: 1)
    }
}

@MainActor @Test func studioNavigationAndOptInDefaults() throws {
    #expect(AppPage.destinations == [.overview, .insights, .meetings, .calendar, .transcribe, .history, .models, .vocabulary, .style])
    let now = Date()
    #expect(ModelDiscovery.due(last: nil, now: now))
    #expect(!ModelDiscovery.due(last: now.addingTimeInterval(-604799), now: now))
    #expect(ModelDiscovery.due(last: now.addingTimeInterval(-604800), now: now))
    var legacy = AppSettings()
    legacy.dictationMode = .toggle
    legacy.shortcut = .functionTap
    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(legacy)) as? [String: Any])
    for key in ["doubleTapFn", "pushToTalkTriggers", "handsFreeTriggers", "maximumRecordingDuration"] { json[key] = nil }
    var settings = try JSONDecoder().decode(AppSettings.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(settings.handsFreeTriggers == [.keyboard(.functionTap)])
    #expect(settings.maximumRecordingDuration == .thirtyMinutes)
    #expect(!settings.doubleTapFn)
    settings.handsFreeTriggers = []
    settings.doubleTapFn = true
    settings.maximumRecordingDuration = .oneHour
    let saved = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
    #expect(saved.doubleTapFn)
    #expect(saved.maximumRecordingDuration == .oneHour)
}

@Test func stalledInputIgnoresOldBuffersAfterReconnect() {
    let progress = AudioCaptureProgress()
    let old = progress.begin()
    progress.receive(through: 20, generation: old)
    #expect(!progress.stalled(at: 22.9, since: 0))
    #expect(progress.stalled(at: 23, since: 0))
    let fresh = progress.begin()
    progress.receive(through: 27, generation: old)
    #expect(progress.stalled(at: 27, since: 24))
    progress.receive(through: 27, generation: fresh)
    #expect(!progress.stalled(at: 27, since: 24))
    progress.cancel()
    #expect(!progress.stalled(at: 100, since: 24))
}

@MainActor @Test func copyUsesTheCurrentDictationWhenHistoryIsOff() {
    let store = LocalStore(directory: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
    let model = AppModel(store: store, startsServices: false)
    model.history = [Transcript(text: "saved", rawText: "raw", duration: 1, modelName: "test", language: "en")]
    model.settings.saveHistory = true
    #expect(model.latestCopyableText == "saved")
    model.settings.saveHistory = false
    #expect(model.latestCopyableText == nil)
    model.partialTranscript = "current"
    #expect(model.latestCopyableText == "current")
    model.phase = .recording
    #expect(model.latestCopyableText == nil)
}

@MainActor @Test func handsFreeDoesNotTakeOverAHeldRecording() {
    let model = AppModel(store: LocalStore(directory: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)), startsServices: false)
    model.settings.handsFreeTriggers = [.mouse(button: 4)]
    model.isHeldSession = true
    for phase in [RecordingPhase.preparing, .recording, .transcribing] {
        model.phase = phase
        let owner = model.activeTrigger
        model.triggerPressed(.mouse(button: 4))
        #expect(model.activeTrigger == owner)
        #expect(model.phase == phase)
    }
}

@Test func modifierChordsStayOutOfLegacySettings() throws {
    let chord = try #require(DictationShortcut(keyCode: 55, modifiers: .shift, key: "Left Command"))
    var settings = AppSettings()
    settings.pushToTalkTriggers = [.keyboard(chord)]
    settings.syncLegacyShortcut()
    let saved = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
    #expect(saved.shortcut == .optionSpace)
    #expect(saved.primaryShortcut == chord)
}

@Test func historyClearReportsUnreadableRecordingFolder() throws {
    let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store = FailedDictationStore(directory: url)
    #expect(try store.clearVerified() == 0)
    try Data("fixture".utf8).write(to: url)
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(throws: (any Error).self) { try store.clearVerified() }
    #expect(FileManager.default.fileExists(atPath: url.path))
}

@MainActor @Test func reversedChordDoesNotRegisterTwice() throws {
    let model = AppModel(store: LocalStore(directory: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)), startsServices: false)
    let a = try #require(DictationShortcut(keyCode: 55, modifiers: .shift, key: "Left Command"))
    let b = try #require(DictationShortcut(keyCode: 56, modifiers: .command, key: "Left Shift"))
    model.applyDictationTriggers(pushToTalk: [.keyboard(a)], handsFree: [.keyboard(b)])
    #expect(model.settings.pushToTalkTriggers == [.keyboard(.optionSpace)])
    #expect(model.settings.handsFreeTriggers.isEmpty)
}
