import Foundation
import Combine

// MARK: - Local Email History

private struct SavedEmailEnvelope: Codable {
    let items: [SavedEmailRecord]
}

@MainActor
final class EmailHistoryStore: ObservableObject {
    @Published private(set) var entries: [SavedEmailRecord]

    private let fileURL: URL
    private let ioQueue = DispatchQueue(label: "com.metacortex.mailai.history-io", qos: .utility)

    init(injectedURL: URL? = nil) {
        entries = []

        let resolvedURL: URL
        if let injected = injectedURL {
            resolvedURL = injected
        } else if let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            let support = dir.appendingPathComponent("MailAI", isDirectory: true)
            try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
            resolvedURL = support.appendingPathComponent("email_history.json", isDirectory: false)
        } else {
            resolvedURL = FileManager.default.temporaryDirectory.appendingPathComponent("mailai_history_fallback.json")
        }

        fileURL = resolvedURL
        loadFromDiskSync()
    }

    // MARK: - Mutations

    func insert(_ record: SavedEmailRecord) {
        entries.insert(record, at: 0)
        persist(entries)
    }

    func delete(id: UUID) {
        entries.removeAll { $0.id == id }
        persist(entries)
    }

    func toggleFavorite(id: UUID) {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[idx].isFavorite.toggle()
        persist(entries)
    }

    func removeAllEntries() {
        entries.removeAll()
        persist(entries)
    }

    // MARK: - File IO

    private func loadFromDiskSync() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            entries = []
            return
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let envelope = try JSONDecoder().decode(SavedEmailEnvelope.self, from: data)
            entries = envelope.items.sorted { $0.createdAt > $1.createdAt }
        } catch {
            entries = []
        }
    }

    private func persist(_ snapshot: [SavedEmailRecord]) {
        let payloadURL = fileURL

        ioQueue.async {
            do {
                let envelope = SavedEmailEnvelope(items: snapshot)
                let data = try JSONEncoder().encode(envelope)

                try data.write(to: payloadURL, options: [.atomic])
            } catch {}
        }
    }
}
