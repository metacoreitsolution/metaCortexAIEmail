import Foundation

// MARK: - API Errors

enum APIServiceError: Error, Equatable {
    case missingAPIKey(for: AIProvider)
    case invalidResponseStatus(Int, detail: String)
    case emptyAssistantOutput
}

// MARK: - System Prompt Builder

enum EmailAISystemPrompts {
    static let emailSpecialist = """
    You are an expert email communications specialist who writes concise, persuasive, accurate \
    workplace email. Respect the user's constraints for tone and length. Do not invent private \
    facts. If unclear, choose safe professional defaults. Prefer clear structure over flair.
    """

    static func localizedLanguageInstruction(isoCode: String) -> String {
        guard isoCode.lowercased() != "en" else { return "" }
        return "\nRespond in language ISO code \(isoCode) for the user's visible output."
    }
}

// MARK: - Streaming API Service

final class APIService: NSObject, @unchecked Sendable {
    nonisolated private let session: URLSession

    override init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 120
        config.timeoutIntervalForResource = 300
        self.session = URLSession(configuration: config)
        super.init()
    }

    init(session: URLSession) {
        self.session = session
        super.init()
    }

    private func sanitizedKey(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    // MARK: - Public Streaming

    /// Emits textual deltas from the assistant (concatenate for full reply).
    func streamText(
        provider: AIProvider,
        anthropicKey: String?,
        openAIKey: String?,
        systemPrompt: String,
        userPrompt: String
    ) async throws -> AsyncThrowingStream<String, Error> {
        switch provider {
        case .anthropic:
            guard let sanitized = sanitizedKey(anthropicKey) else { throw APIServiceError.missingAPIKey(for: .anthropic) }
            let body = anthropicPayload(system: systemPrompt, user: userPrompt)
            let request = try anthropicRequest(apiKey: sanitized, body: body)
            return try await openSSEStream(request: request, parse: Self.parseAnthropicDataLine(_:))

        case .openAI:
            guard let sanitized = sanitizedKey(openAIKey) else { throw APIServiceError.missingAPIKey(for: .openAI) }
            let body = openAIPayload(system: systemPrompt, user: userPrompt)
            let request = try openAIRequest(apiKey: sanitized, body: body)
            return try await openSSEStream(request: request, parse: Self.parseOpenAIDataLine(_:))
        }
    }

    /// Collects streamed text with backoff retries suitable as a fallback collector.
    func completeTextNonStreamingWithRetry(
        provider: AIProvider,
        anthropicKey: String?,
        openAIKey: String?,
        systemPrompt: String,
        userPrompt: String,
        maxRetries: Int = 2
    ) async throws -> String {
        var attempt = 0
        var lastError: Error?
        while attempt <= maxRetries {
            do {
                let stream = try await streamText(
                    provider: provider,
                    anthropicKey: anthropicKey,
                    openAIKey: openAIKey,
                    systemPrompt: systemPrompt,
                    userPrompt: userPrompt
                )
                var full = ""
                for try await piece in stream {
                    full.append(piece)
                }
                let trimmed = full.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { throw APIServiceError.emptyAssistantOutput }
                return full
            } catch {
                lastError = error
                attempt += 1
                try await Task.sleep(nanoseconds: UInt64.pow(2, attempt) * 150_000_000)
            }
        }
        throw lastError ?? APIServiceError.emptyAssistantOutput
    }

    // MARK: - Requests

    private func anthropicRequest(apiKey: String, body: [String: Any]) throws -> URLRequest {
        var req = URLRequest(url: AppConfiguration.anthropicAPIURL)
        req.httpMethod = "POST"
        req.addValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.addValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.addValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }

    private func openAIRequest(apiKey: String, body: [String: Any]) throws -> URLRequest {
        var req = URLRequest(url: AppConfiguration.openAIChatURL)
        req.httpMethod = "POST"
        req.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.addValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }

    private func anthropicPayload(system: String, user: String) -> [String: Any] {
        [
            "model": AppConfiguration.anthropicModel,
            "max_tokens": 4096,
            "stream": true,
            "system": system,
            "messages": [
                ["role": "user", "content": [["type": "text", "text": user]]]
            ]
        ]
    }

    private func openAIPayload(system: String, user: String) -> [String: Any] {
        [
            "model": AppConfiguration.openAIModel,
            "stream": true,
            "temperature": 0.7,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": user]
            ]
        ]
    }

    // MARK: - SSE

    private func openSSEStream(
        request: URLRequest,
        parse: @escaping (String) -> String?
    ) async throws -> AsyncThrowingStream<String, Error> {
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIServiceError.invalidResponseStatus(-1, detail: "No HTTPURLResponse.")
        }
        guard (200...299).contains(http.statusCode) else {
            let detailData = await collectRemaining(bytes)
            let text = String(data: detailData, encoding: .utf8) ?? ""
            throw APIServiceError.invalidResponseStatus(http.statusCode, detail: text)
        }

        return AsyncThrowingStream<String, Error> { continuation in
            let task = Task {
                final class FinishState: @unchecked Sendable {
                    private let lock = NSLock()
                    private var ended = false
                    func finishIfNeeded(_ body: () -> Void) {
                        lock.lock()
                        defer { lock.unlock() }
                        guard !ended else { return }
                        ended = true
                        body()
                    }
                }
                let finishState = FinishState()
                do {
                    var lineFragments = ""
                    func flushLine(_ rawLine: String) {
                        let line = rawLine.trimmingCharacters(in: .whitespaces)
                        guard !line.isEmpty, !line.hasPrefix(":"), !line.hasPrefix("event:") else {
                            return
                        }
                        if line.hasPrefix("data:") {
                            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                            if payload == "[DONE]" {
                                finishState.finishIfNeeded {
                                    continuation.finish()
                                }
                                return
                            }
                            if let piece = parse(String(payload)) {
                                continuation.yield(piece)
                            }
                        }
                    }

                    for try await byte in bytes {
                        guard let scalar = Unicode.Scalar(UInt32(byte)) else { continue }
                        let ch = Character(scalar)
                        if ch.isNewline {
                            flushLine(lineFragments)
                            lineFragments = ""
                        } else {
                            lineFragments.append(ch)
                        }
                    }
                    if !lineFragments.isEmpty {
                        flushLine(lineFragments)
                    }
                    finishState.finishIfNeeded {
                        continuation.finish()
                    }
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { @Sendable termination in
                if case .cancelled = termination {
                    task.cancel()
                }
            }
        }
    }

    private func collectRemaining(_ bytes: URLSession.AsyncBytes) async -> Data {
        var data = Data()
        var iterator = bytes.makeAsyncIterator()
        while let chunk = try? await iterator.next() {
            data.append(chunk)
        }
        return data
    }

    private static func parseOpenAIDataLine(_ jsonLine: String) -> String? {
        guard let data = jsonLine.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = obj["choices"] as? [[String: Any]],
              let delta = choices.first?["delta"] as? [String: Any],
              let content = delta["content"] as? String else {
            return nil
        }
        return content
    }

    private static func parseAnthropicDataLine(_ jsonLine: String) -> String? {
        guard let data = jsonLine.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        guard let type = obj["type"] as? String, type == "content_block_delta" else { return nil }
        guard let delta = obj["delta"] as? [String: Any],
              let deltaType = delta["type"] as? String,
              deltaType == "text_delta",
              let text = delta["text"] as? String else {
            return nil
        }
        return text
    }
}

// MARK: - UInt64 pow helper

extension UInt64 {
    static func pow(_ base: Int, _ exponent: Int) -> UInt64 {
        var result = 1 as UInt64
        for _ in 0 ..< exponent { result *= UInt64(base) }
        return result
    }
}
