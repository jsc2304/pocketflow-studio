import BetterWisprCore
import CryptoKit
import SwiftUI

/// The feed can announce checkpoints. Only compiled providers can install or select them.
struct ModelBulletin: Codable, Equatable, Sendable {
    struct Entry: Codable, Equatable, Identifiable, Sendable {
        let id: String
        let name: String
        let size: String
        let details: String
        let minimumOS: Int
        let replaces: String?
    }
    let revision: Int
    let entries: [Entry]

    struct Envelope: Codable { let payload: Data; let signature: Data }
    static let limit = 64 * 1024
    enum Failure: Error { case invalid, unavailable }

    static func verify(_ data: Data, key: Data, minimumRevision: Int) throws -> ModelBulletin {
        guard data.count <= limit else { throw Failure.invalid }
        let envelope = try JSONDecoder().decode(Envelope.self, from: data)
        let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: key)
        guard publicKey.isValidSignature(envelope.signature, for: envelope.payload) else { throw Failure.invalid }
        let feed = try JSONDecoder().decode(Self.self, from: envelope.payload)
        guard feed.revision >= max(1, minimumRevision), feed.entries.count <= 100,
              Set(feed.entries.map(\.id)).count == feed.entries.count,
              feed.entries.allSatisfy({ entry in
                  entry.id.range(of: "^[a-z0-9-]{1,80}$", options: .regularExpression) != nil &&
                  !entry.name.isEmpty && entry.name.count <= 120 && entry.details.count <= 512 &&
                  entry.size.count <= 32 && entry.minimumOS >= 14 && entry.replaces != entry.id
              }) else { throw Failure.invalid }
        return feed
    }

    @concurrent static func fetch() async throws -> Data {
        let url = URL(string: "https://github.com/jsc2304/pocketflow-studio/releases/latest/download/models.signed.json")!
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForResource = 20
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              response.expectedContentLength <= limit else { throw Failure.unavailable }
        var data = Data()
        for try await byte in bytes {
            guard data.count < limit else { throw Failure.invalid }
            data.append(byte)
        }
        return data
    }
}

@Observable @MainActor final class ModelDiscovery {
    private(set) var bulletin: ModelBulletin?
    private(set) var checking = false
    private(set) var message = ""
    private let defaults: UserDefaults
    private let key: Data?
    static let weekly = "studio.catalog.weekly"
    private static let cache = "studio.catalog.signed"
    private static let attempt = "studio.catalog.attempt"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        key = (Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String).flatMap { Data(base64Encoded: $0) }
        if let key, let data = defaults.data(forKey: Self.cache) {
            bulletin = try? ModelBulletin.verify(data, key: key, minimumRevision: 1)
        }
    }

    static func due(last: Date?, now: Date) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= 7 * 86400
    }

    func check(automatic: Bool = false) async {
        guard !checking else { return }
        if automatic {
            guard defaults.bool(forKey: Self.weekly),
                  Self.due(last: defaults.object(forKey: Self.attempt) as? Date, now: .now) else { return }
        }
        guard let key else { message = "Model checks require a build with the Studio update key."; return }
        checking = true
        defaults.set(Date(), forKey: Self.attempt)
        defer { checking = false }
        do {
            let data = try await ModelBulletin.fetch()
            let next = try ModelBulletin.verify(data, key: key, minimumRevision: bulletin?.revision ?? 1)
            defaults.set(data, forKey: Self.cache)
            bulletin = next
            message = "Verified catalog \(next.revision) · \(Date.now.formatted())"
        } catch {
            message = bulletin == nil ? "Signed catalog unavailable. Showing built-in models." : "Check failed. Showing the last verified catalog."
        }
    }
}

struct ModelDiscoverySection: View {
    let model: AppModel
    @AppStorage(ModelDiscovery.weekly) private var weekly = false

    var body: some View {
        let discovery = model.discovery
        Section("Model updates") {
            HStack {
                Button(discovery.checking ? "Checking…" : "Check for New Models") { Task { await discovery.check() } }
                    .disabled(discovery.checking)
                Button("Compare Models…") { model.studioPanel = .compare }
                Spacer()
                Toggle("Check weekly", isOn: $weekly)
                    .onChange(of: weekly) { if weekly { Task { await discovery.check(automatic: true) } } }
            }
            Text("Checks signed announcements on GitHub. Downloads and switching are separate actions.")
                .font(.caption).foregroundStyle(.secondary)
            if !discovery.message.isEmpty { Text(discovery.message).font(.callout) }
            ForEach(discovery.bulletin?.entries ?? []) { entry in
                let known = SpeechModel.catalog.first { $0.id == entry.id }
                let replacing = SpeechModel.catalog.first { $0.id == entry.replaces && model.isModelInstalled($0) }
                if known.map({ !model.isModelInstalled($0) }) ?? true {
                    VStack(alignment: .leading) {
                        Text(verbatim: "\(entry.name) · \(entry.size)").bold()
                        if let replacing { Text("Update for \(replacing.localizedName)") }
                        Text(verbatim: entry.details)
                        if entry.minimumOS > ProcessInfo.processInfo.operatingSystemVersion.majorVersion {
                            Text("Requires macOS \(entry.minimumOS) or later")
                        } else if known == nil {
                            Button("Requires Studio update · Check for Updates…") { model.updater.checkForUpdates() }
                                .disabled(!model.updater.canCheckForUpdates)
                        } else { Text("Available below in On this Mac") }
                    }
                }
            }
        }
    }
}
