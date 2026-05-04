import Foundation

// MARK: - AI Provider

enum AIProvider: String, CaseIterable, Identifiable {
    case anthropic
    case openAI

    static let defaultRaw = AIProvider.anthropic.rawValue

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .anthropic: return "Claude"
        case .openAI: return "GPT-4o"
        }
    }
}

// MARK: - Email Categories

enum EmailCategory: String, CaseIterable, Identifiable {
    case coldOutreach = "Cold outreach"
    case followUp = "Follow-up"
    case thankYou = "Thank you"
    case apology = "Apology"
    case meetingRequest = "Meeting request"
    case salesPitch = "Sales pitch"
    case jobApplication = "Job application"
    case customerSupport = "Customer support"
    case internalUpdate = "Internal update"

    var id: String { rawValue }
}

// MARK: - Generator Tones (free vs pro)

enum GeneratorTone: String, CaseIterable, Identifiable {
    case auto = "Auto"
    case professional = "Professional"
    case friendly = "Friendly"
    case concise = "Concise"
    case persuasive = "Persuasive"
    case inspirational = "Inspirational"
    case empathetic = "Empathetic"
    case cooperative = "Cooperative"
    case critical = "Critical"
    case positive = "Positive"
    case worried = "Worried"
    case surprised = "Surprised"
    case optimistic = "Optimistic"
    case polite = "Polite"
    case assertive = "Assertive"

    /// Tones gated behind Pro subscription.
    var requiresPro: Bool {
        switch self {
        case .persuasive, .inspirational, .critical, .assertive: return true
        default: return false
        }
    }

    var id: String { rawValue }
}

enum ResponseFormat: String, CaseIterable, Identifiable {
    case email = "Email"
    case chat = "Chat"
    case markdown = "Markdown"

    var id: String { rawValue }
}

enum EmojiPreference: String, CaseIterable, Identifiable {
    case noEmoji = "No emoji"
    case useEmoji = "Use emoji"

    var id: String { rawValue }
}

// MARK: - Reply Style

enum ReplyStyle: String, CaseIterable, Identifiable {
    case formal = "Formal"
    case neutral = "Neutral"
    case friendly = "Friendly"

    var id: String { rawValue }
}

// MARK: - History Feature Tag

enum EmailLengthTier: String, CaseIterable, Identifiable {
    case short = "Short"
    case medium = "Medium"
    case long = "Long"

    var id: String { rawValue }

    var promptHint: String {
        switch self {
        case .short: return "Roughly three short paragraphs (under ~120 words) unless constrained by language."
        case .medium: return "Roughly 150–230 words balanced detail."
        case .long: return "Roughly 280–380 words comprehensive but still skimmable."
        }
    }
}

enum HistoryFeature: String, CaseIterable {
    case generate
    case reply
    case rewriteTone
    case proofread
    case subjects
    case shortenExpand
    case followUp
    case human
}

extension HistoryFeature {
    /// User-facing label in history lists (distinct from persisted `rawValue`).
    var listLabel: String {
        switch self {
        case .generate: return "Write"
        case .reply: return "Reply"
        case .rewriteTone: return "Tone"
        case .proofread: return "Grammar"
        case .subjects: return "Subjects"
        case .shortenExpand: return "Trim"
        case .followUp: return "Follow-up"
        case .human: return "Human"
        }
    }
}
