import Foundation

// MARK: - Persisted Draft Record

/// On-device persisted artifact (Codable). Used by `EmailHistoryStore` for iOS 15-compatible storage.
struct SavedEmailRecord: Codable, Equatable, Identifiable {
    var id: UUID
    var createdAt: Date
    var title: String
    var subjectLine: String
    var body: String
    var featureRaw: String
    var emailCategoryRaw: String?
    var isFavorite: Bool

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        title: String,
        subjectLine: String,
        body: String,
        feature: HistoryFeature,
        emailCategory: EmailCategory?,
        isFavorite: Bool = false
    ) {
        self.id = id
        self.createdAt = createdAt
        self.title = title
        self.subjectLine = subjectLine
        self.body = body
        self.featureRaw = feature.rawValue
        self.emailCategoryRaw = emailCategory?.rawValue
        self.isFavorite = isFavorite
    }

    var feature: HistoryFeature {
        HistoryFeature(rawValue: featureRaw) ?? .generate
    }

    var emailCategory: EmailCategory? {
        guard let raw = emailCategoryRaw else { return nil }
        return EmailCategory(rawValue: raw)
    }
}
