import Foundation
import SwiftUI

// MARK: - Stream Collector

private func collectStreamPieces(_ stream: AsyncThrowingStream<String, Error>) async throws -> String {
    var buffer = ""
    for try await piece in stream {
        buffer.append(piece)
    }
    return buffer
}

private extension UsageManager.UsageError {
    func message() -> String { localizedDescription }
}

extension String {
    fileprivate var nilIfBlankTrimmed: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}

// MARK: - Email Generator

@MainActor
final class EmailGeneratorViewModel: ObservableObject {
    @Published var purpose: String = ""
    @Published var recipientName: String = ""
    @Published var recipientRole: String = ""
    @Published var keyPoints: String = ""
    @Published var tone: GeneratorTone = .professional
    @Published var length: EmailLengthTier = .medium
    @Published var category: EmailCategory = .coldOutreach
    @Published var languageCode: String = "en"
    @Published var responseFormat: ResponseFormat = .email
    @Published var emojiPreference: EmojiPreference = .noEmoji

    @Published private(set) var subjectLineResult: String = ""
    @Published private(set) var bodyResult: String = ""
    @Published private(set) var combinedOutput: String = ""
    @Published var isGenerating = false
    @Published var errorMessage: String?

    private let apiService: APIService
    private let usageManager: UsageManager

    init(apiService: APIService = APIService(), usageManager: UsageManager = UsageManager()) {
        self.apiService = apiService
        self.usageManager = usageManager
    }

    func cancelGeneration() {
        isGenerating = false
    }

    func generate(appState: AppState, isSubscribed: Bool) {
        guard !purpose.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Purpose is required."
            return
        }
        if tone.requiresPro && !isSubscribed {
            errorMessage = "This tone requires MailAI Pro."
            return
        }

        combinedOutput = ""
        subjectLineResult = ""
        bodyResult = ""
        errorMessage = nil
        isGenerating = true

        Task {
            await runGeneration(appState: appState, isSubscribed: isSubscribed)
        }
    }

    private func runGeneration(appState: AppState, isSubscribed: Bool) async {
        defer { isGenerating = false }
        do {
            if !isSubscribed {
                try usageManager.recordGeneration(isSubscribed: false)
            }
            let systemPrompt = EmailAISystemPrompts.emailSpecialist +
                EmailAISystemPrompts.localizedLanguageInstruction(isoCode: languageCode)
            let userPrompt = EmailGeneratorPrompts.userEnvelope(
                category: category,
                tone: tone,
                length: length,
                responseFormat: responseFormat,
                emojiPreference: emojiPreference,
                recipientName: recipientName,
                recipientRole: recipientRole,
                purpose: purpose,
                keyPoints: keyPoints,
                languageCode: languageCode
            )
            let stream = try await apiService.streamText(
                provider: appState.preferredAIProvider,
                anthropicKey: appState.anthropicApiKeyStored.nilIfBlankTrimmed,
                openAIKey: appState.openAiApiKeyStored.nilIfBlankTrimmed,
                systemPrompt: systemPrompt,
                userPrompt: userPrompt
            )
            for try await piece in stream where !Task.isCancelled {
                combinedOutput.append(piece)
            }
            Self.parseStructuredEmail(from: combinedOutput, subject: &subjectLineResult, body: &bodyResult)
            AnalyticsService.shared.capture("email_generated", properties: ["tone": tone.rawValue])
        } catch let limit as UsageManager.UsageError {
            errorMessage = limit.message()
        } catch {
            errorMessage = "Streaming stalled — retrying with resilient mode."
            await retryAfterStreamFailure(appState: appState)
            if combinedOutput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func retryAfterStreamFailure(appState: AppState) async {
        combinedOutput = ""
        let systemPrompt = EmailAISystemPrompts.emailSpecialist +
            EmailAISystemPrompts.localizedLanguageInstruction(isoCode: languageCode)
        let userPrompt = EmailGeneratorPrompts.userEnvelope(
            category: category,
            tone: tone,
            length: length,
            responseFormat: responseFormat,
            emojiPreference: emojiPreference,
            recipientName: recipientName,
            recipientRole: recipientRole,
            purpose: purpose,
            keyPoints: keyPoints,
            languageCode: languageCode
        )
        do {
            let rebuilt = try await apiService.completeTextNonStreamingWithRetry(
                provider: appState.preferredAIProvider,
                anthropicKey: appState.anthropicApiKeyStored.nilIfBlankTrimmed,
                openAIKey: appState.openAiApiKeyStored.nilIfBlankTrimmed,
                systemPrompt: systemPrompt,
                userPrompt: userPrompt
            )
            combinedOutput = rebuilt
            Self.parseStructuredEmail(from: rebuilt, subject: &subjectLineResult, body: &bodyResult)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private static func parseStructuredEmail(from combined: String, subject: inout String, body: inout String) {
        guard let subjectRange = combined.range(of: "SUBJECT:", options: .caseInsensitive),
              let bodyRange = combined.range(of: "BODY:", options: .caseInsensitive),
              subjectRange.upperBound <= bodyRange.lowerBound else {
            subject = combined.split(separator: "\n").first.map(String.init) ?? "Draft"
            body = combined
            return
        }
        let subjectChunk = combined[subjectRange.upperBound ..< bodyRange.lowerBound]
        subject = subjectChunk.trimmingCharacters(in: .whitespacesAndNewlines)
        let rest = combined[bodyRange.upperBound ..< combined.endIndex].trimmingCharacters(in: .whitespacesAndNewlines)
        body = String(rest)
        if subject.isEmpty { subject = "Draft" }
    }

    func save(store: EmailHistoryStore) {
        let titleSnippet = subjectLineResult.isEmpty
            ? String(combinedOutput.prefix(52).trimmingCharacters(in: .whitespacesAndNewlines))
            : subjectLineResult

        let record = SavedEmailRecord(
            title: titleSnippet.isEmpty ? "Draft" : titleSnippet,
            subjectLine: subjectLineResult.isEmpty ? titleSnippet : subjectLineResult,
            body: bodyResult.isEmpty ? combinedOutput : bodyResult,
            feature: .generate,
            emailCategory: category
        )
        store.insert(record)
        AnalyticsService.shared.capture("history_saved", properties: [:])
    }
}

// MARK: - Prompt Helpers

private enum EmailGeneratorPrompts {
    static func userEnvelope(
        category: EmailCategory,
        tone: GeneratorTone,
        length: EmailLengthTier,
        responseFormat: ResponseFormat,
        emojiPreference: EmojiPreference,
        recipientName: String,
        recipientRole: String,
        purpose: String,
        keyPoints: String,
        languageCode: String
    ) -> String {
        """
        Draft a polished email matching category: \(category.rawValue).
        Tone requirement: \(tone.rawValue).
        Length guidance: \(length.promptHint)
        Response format preference: \(responseFormat.rawValue).
        Emoji preference: \(emojiPreference.rawValue).
        Recipient name: \(recipientName.isEmpty ? "unspecified" : recipientName).
        Recipient role/context: \(recipientRole.isEmpty ? "unspecified" : recipientRole).

        Purpose/context:
        \(purpose)

        Key points user wants included (bullets allowed inside):
        \(keyPoints)

        Produce output ONLY in this format (uppercase markers required):
        SUBJECT: ...
        BODY:
        …professional tone with courteous closing …
        ---
        Localization: target lang ISO \(languageCode).
        Never fabricate contracts, quotas, discounts, legal outcomes, or private data.
        """
    }
}

// MARK: - Smart Reply

@MainActor
final class SmartReplyViewModel: ObservableObject {
    @Published var incomingEmail: String = ""
    @Published var replyGoal: String = ""
    @Published var tone: GeneratorTone = .professional
    @Published var length: EmailLengthTier = .medium
    @Published var languageCode: String = "en"
    @Published var responseFormat: ResponseFormat = .email
    @Published var emojiPreference: EmojiPreference = .noEmoji
    @Published private(set) var outputAll: String = ""
    @Published var isGenerating = false
    @Published var errorMessage: String?

    private let apiService: APIService
    private let usageManager: UsageManager

    init(apiService: APIService = APIService(), usageManager: UsageManager = UsageManager()) {
        self.apiService = apiService
        self.usageManager = usageManager
    }

    func composeReplies(appState: AppState, isSubscribed: Bool) {
        guard !incomingEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Paste the incoming thread first."
            return
        }
        if tone.requiresPro && !isSubscribed {
            errorMessage = "This tone requires MailAI Pro."
            return
        }
        outputAll = ""
        errorMessage = nil
        isGenerating = true
        Task {
            defer { isGenerating = false }
            do {
                if !isSubscribed {
                    try usageManager.recordGeneration(isSubscribed: false)
                }
                let systemPrompt = EmailAISystemPrompts.emailSpecialist +
                    EmailAISystemPrompts.localizedLanguageInstruction(isoCode: languageCode)
                let prompt = SmartReplyPrompts.template(
                    incomingEmail: incomingEmail,
                    replyGoal: replyGoal,
                    tone: tone,
                    length: length,
                    responseFormat: responseFormat,
                    emojiPreference: emojiPreference
                )
                let stream = try await apiService.streamText(
                    provider: appState.preferredAIProvider,
                    anthropicKey: appState.anthropicApiKeyStored.nilIfBlankTrimmed,
                    openAIKey: appState.openAiApiKeyStored.nilIfBlankTrimmed,
                    systemPrompt: systemPrompt,
                    userPrompt: prompt
                )
                outputAll = try await collectStreamPieces(stream)
                AnalyticsService.shared.capture("smart_reply", properties: [:])
            } catch let limit as UsageManager.UsageError {
                errorMessage = limit.message()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func save(store: EmailHistoryStore) {
        let title = incomingEmail.prefix(52).trimmingCharacters(in: .whitespacesAndNewlines)
        let record = SavedEmailRecord(
            title: String(title),
            subjectLine: "Smart Reply Bundle",
            body: outputAll,
            feature: .reply,
            emailCategory: nil
        )
        store.insert(record)
    }
}

private enum SmartReplyPrompts {
    static func template(
        incomingEmail: String,
        replyGoal: String,
        tone: GeneratorTone,
        length: EmailLengthTier,
        responseFormat: ResponseFormat,
        emojiPreference: EmojiPreference
    ) -> String {
        let goalClause = replyGoal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ""
            : """
            Reply goal / constraints from the user (honor faithfully if consistent with facts in the thread):
            \(replyGoal)

            """

        return """
        Using the THREAD below craft three labelled reply drafts ONLY (no preamble):
        ### FORMAL ###
        Subject:
        ...

        ### NEUTRAL ###
        Subject:
        ...

        ### FRIENDLY ###
        Subject:
        ...

        \(goalClause)

        Style preferences:
        - Tone emphasis: \(tone.rawValue)
        - Length guidance: \(length.promptHint)
        - Output format: \(responseFormat.rawValue)
        - Emoji preference: \(emojiPreference.rawValue)

        THREAD START
        \(incomingEmail)
        THREAD END

        Constraints: Never invent factual agreements. Keep actionable next steps courteous.
        """
    }
}

// MARK: - Proofreading

@MainActor
final class ProofreaderViewModel: ObservableObject {
    @Published var composition: String = ""
    @Published private(set) var auditedCopy: String = ""
    @Published var isGenerating = false
    @Published var errorMessage: String?

    private let apiService: APIService
    private let usageManager: UsageManager

    init(apiService: APIService = APIService(), usageManager: UsageManager = UsageManager()) {
        self.apiService = apiService
        self.usageManager = usageManager
    }

    func proofread(appState: AppState, isSubscribed: Bool) {
        guard !composition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Paste mail text to audit."
            return
        }

        auditedCopy = ""
        errorMessage = nil
        isGenerating = true
        Task {
            defer { isGenerating = false }
            do {
                if !isSubscribed {
                    try usageManager.recordGeneration(isSubscribed: false)
                }
                let prompt = ProofreaderPrompts.template(mail: composition)
                let stream = try await apiService.streamText(
                    provider: appState.preferredAIProvider,
                    anthropicKey: appState.anthropicApiKeyStored.nilIfBlankTrimmed,
                    openAIKey: appState.openAiApiKeyStored.nilIfBlankTrimmed,
                    systemPrompt: EmailAISystemPrompts.emailSpecialist,
                    userPrompt: prompt
                )
                for try await piece in stream where !Task.isCancelled {
                    auditedCopy.append(piece)
                }
                AnalyticsService.shared.capture("proofread", properties: [:])
            } catch let limit as UsageManager.UsageError {
                errorMessage = limit.message()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func save(store: EmailHistoryStore) {
        let snippet = auditedCopy.prefix(54).trimmingCharacters(in: .whitespacesAndNewlines)
        let record = SavedEmailRecord(
            title: snippet.isEmpty ? "Audit" : String(snippet),
            subjectLine: "Proofreading Notes",
            body: auditedCopy,
            feature: .proofread,
            emailCategory: nil
        )
        store.insert(record)
    }
}

private enum ProofreaderPrompts {
    static func template(mail: String) -> String {
        """
        Provide structured proofreading for MAIL_INPUT:
        SECTION A — Observation Log:
        • bullet each spelling/grammar/clarity risk referencing short quotes.

        SECTION B — Polished Email:
        Revised copy tightening tone/clarity WITHOUT inventing contractual facts.

        MAIL_INPUT:
        \(mail)
        """
    }
}

// MARK: - Humanize

@MainActor
final class HumanizeViewModel: ObservableObject {
    @Published var source: String = ""
    @Published private(set) var result: String = ""
    @Published var isGenerating = false
    @Published var errorMessage: String?

    private let apiService: APIService
    private let usageManager: UsageManager

    init(apiService: APIService = APIService(), usageManager: UsageManager = UsageManager()) {
        self.apiService = apiService
        self.usageManager = usageManager
    }

    func humanize(appState: AppState, isSubscribed: Bool) {
        guard !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Paste text to convert first."
            return
        }

        result = ""
        errorMessage = nil
        isGenerating = true

        Task {
            defer { isGenerating = false }
            do {
                if !isSubscribed {
                    try usageManager.recordGeneration(isSubscribed: false)
                }
                let iso = appState.preferredLanguageISO
                let systemPrompt = EmailAISystemPrompts.emailSpecialist +
                    EmailAISystemPrompts.localizedLanguageInstruction(isoCode: iso)
                let userPrompt = HumanizePrompts.template(text: source, languageISO: iso)
                let stream = try await apiService.streamText(
                    provider: appState.preferredAIProvider,
                    anthropicKey: appState.anthropicApiKeyStored.nilIfBlankTrimmed,
                    openAIKey: appState.openAiApiKeyStored.nilIfBlankTrimmed,
                    systemPrompt: systemPrompt,
                    userPrompt: userPrompt
                )
                for try await piece in stream where !Task.isCancelled {
                    result.append(piece)
                }
                AnalyticsService.shared.capture("humanize", properties: [:])
            } catch let limit as UsageManager.UsageError {
                errorMessage = limit.message()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func save(store: EmailHistoryStore) {
        let snippet = source.prefix(52).trimmingCharacters(in: .whitespacesAndNewlines)
        let record = SavedEmailRecord(
            title: snippet.isEmpty ? "Human write" : String(snippet),
            subjectLine: "Human write",
            body: result,
            feature: .human,
            emailCategory: nil
        )
        store.insert(record)
    }
}

private enum HumanizePrompts {
    static func template(text: String, languageISO: String) -> String {
        """
        Rewrite SOURCE so it reads as natural, warm, human-authored prose matching language ISO \(languageISO).
        Preserve meaning and factual content; avoid stiff AI clichés.
        Output only the rewritten prose with no preamble or meta commentary.

        SOURCE:
        \(text)
        """
    }
}
