import Foundation

/// Calls `onChange` on the main actor after files were added, replaced or removed in one folder,
/// for example by a sync tool. Bursts of changes are coalesced; the folder is created if it is missing.
@MainActor
public final class DirectoryWatcher {
    private var source: (any DispatchSourceFileSystemObject)?
    private var pending: Task<Void, Never>?

    public init?(directory: URL, delay: Duration = .milliseconds(500), onChange: @escaping @MainActor () -> Void) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        let descriptor = open(directory.path, O_EVTONLY)
        guard descriptor >= 0 else { return nil }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .delete, .rename], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.pending?.cancel()
                self.pending = Task { @MainActor in
                    try? await Task.sleep(for: delay)
                    guard !Task.isCancelled else { return }
                    onChange()
                }
            }
        }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        self.source = source
    }

    isolated deinit {
        pending?.cancel()
        source?.cancel()
    }
}
