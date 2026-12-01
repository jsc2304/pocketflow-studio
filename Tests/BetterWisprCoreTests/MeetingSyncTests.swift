import Foundation
import Testing
@testable import BetterWisprCore

private func meeting(_ title: String, at seconds: TimeInterval) -> Meeting {
    Meeting(title: title, createdAt: Date(timeIntervalSince1970: seconds), duration: 60, notes: "", segments: [], modelName: "test", language: "en")
}

private func temporaryStore() -> MeetingStore {
    MeetingStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("Meetings"))
}

@Test func syncConflictCopiesAreReportedNotListedAsSecondMeeting() throws {
    let store = temporaryStore()
    defer { try? FileManager.default.removeItem(at: store.directory.deletingLastPathComponent()) }
    let original = meeting("Weekly", at: 1_000)
    try store.save(original)
    let file = store.directory.appendingPathComponent("\(original.id.uuidString).json")
    let copy = store.directory.appendingPathComponent("\(original.id.uuidString).sync-conflict-20261201-120000-ABCDEFG.json")
    try FileManager.default.copyItem(at: file, to: copy)

    let loaded = store.load()
    #expect(loaded.meetings.map(\.id) == [original.id])
    #expect(loaded.unreadable.map(\.lastPathComponent) == [copy.lastPathComponent])
    #expect(FileManager.default.fileExists(atPath: copy.path))
}

@Test func mergeFollowsDiskExceptForKeptMeetings() {
    let recording = meeting("Recording here", at: 3_000)
    let edited = meeting("Edited elsewhere", at: 2_000)
    let removedElsewhere = meeting("Deleted on other Mac", at: 1_000)
    let arrived = meeting("New from other Mac", at: 4_000)
    var stale = recording
    stale.title = "Older copy on disk"
    var newer = edited
    newer.notes = "Synced notes"

    let merged = MeetingStore.merge([recording, edited, removedElsewhere], with: [stale, newer, arrived], keeping: [recording.id])

    #expect(merged.map(\.id) == [arrived.id, recording.id, edited.id])
    #expect(merged[1].title == "Recording here")
    #expect(merged[2].notes == "Synced notes")
}

@Test func mergeKeepsUnsavedMeetingMissingOnDisk() {
    let unsaved = meeting("Save failed", at: 1_000)
    #expect(MeetingStore.merge([unsaved], with: [], keeping: [unsaved.id]) == [unsaved])
}

@MainActor @Test func watcherReportsFileArrivingFromOutside() async throws {
    let store = temporaryStore()
    defer { try? FileManager.default.removeItem(at: store.directory.deletingLastPathComponent()) }
    var changes = 0
    let watcher = try #require(DirectoryWatcher(directory: store.directory, delay: .milliseconds(50)) { changes += 1 })
    try store.save(meeting("Synced", at: 1_000))
    for _ in 0..<100 where changes == 0 { try await Task.sleep(for: .milliseconds(50)) }
    #expect(changes == 1)
    #expect(store.load().meetings.count == 1)
    _ = watcher
}
