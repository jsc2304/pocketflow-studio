import Foundation

public struct MeetingStore: Sendable {
    public let directory: URL

    public init(directory: URL? = nil) {
        self.directory = directory ?? URL.applicationSupportDirectory
            .appendingPathComponent("PocketFlow Studio", isDirectory: true)
            .appendingPathComponent("Meetings", isDirectory: true)
    }

    private struct File: Codable {
        var version: Int
        var meeting: Meeting?
    }

    /// Returns meetings newest first; files that fail to decode or use another version are reported and left alone.
    public func load() -> (meetings: [Meeting], unreadable: [URL]) {
        guard let urls = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return ([], []) }
        var meetings: [Meeting] = []
        var unreadable: [URL] = []
        for url in urls where url.pathExtension == "json" {
            // A file counts only under its own meeting id; copies such as a sync tool's
            // `<id>.sync-conflict-….json` are reported with the unreadable files and left alone.
            if let file = try? JSONDecoder().decode(File.self, from: Data(contentsOf: url)), file.version == 1, let meeting = file.meeting,
               url.deletingPathExtension().lastPathComponent == meeting.id.uuidString, Self.hasValidTimes(meeting) {
                meetings.append(meeting)
            } else {
                unreadable.append(url)
            }
        }
        return (meetings.sorted { $0.createdAt > $1.createdAt }, unreadable.sorted { $0.lastPathComponent < $1.lastPathComponent })
    }

    /// Combines a fresh `load()` with the meetings in memory after files changed on disk, e.g. synced from another Mac.
    /// Meetings in `keep` (recording, transcribing or with unsaved edits) stay as they are in memory; every other
    /// meeting follows the disk, so new files appear and deleted ones disappear.
    public static func merge(_ current: [Meeting], with disk: [Meeting], keeping keep: Set<UUID>) -> [Meeting] {
        let kept = current.filter { keep.contains($0.id) }
        let keptIDs = Set(kept.map(\.id))
        return (kept + disk.filter { !keptIDs.contains($0.id) }).sorted { $0.createdAt > $1.createdAt }
    }

    // Display and search convert times to whole seconds. Keep fractional timestamps
    // and preroll offsets from older recordings, but reject unrepresentable values.
    private static func hasValidTimes(_ meeting: Meeting) -> Bool {
        meeting.duration >= 0 && Int(exactly: meeting.duration.rounded()) != nil
            && meeting.segments.allSatisfy {
                $0.duration >= 0 && Int(exactly: $0.start.rounded(.towardZero)) != nil
                    && Int(exactly: ($0.start + $0.duration).rounded()) != nil
            }
    }

    public func save(_ meeting: Meeting) throws {
        guard Self.hasValidTimes(meeting) else { throw CocoaError(.coderInvalidValue) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                               attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let url = url(for: meeting.id)
        try encoder.encode(File(version: 1, meeting: meeting)).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    public func delete(id: UUID) throws {
        let url = url(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    func url(for id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).json")
    }
}
