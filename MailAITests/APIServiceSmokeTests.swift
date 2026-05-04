import Foundation
@testable import MailAI
import XCTest

final class APIServiceSmokeTests: XCTestCase {
    func testMissingAnthropicKeySurfacesDedicatedError() async throws {
        let service = APIService()
        try await XCTAssertThrowsErrorAsync(
            execute: {
                _ = try await service.streamText(
                    provider: .anthropic,
                    anthropicKey: nil,
                    openAIKey: "sk-live",
                    systemPrompt: "sys",
                    userPrompt: "user"
                )
            },
            matches: {
                XCTAssertEqual($0 as? APIServiceError, APIServiceError.missingAPIKey(for: .anthropic))
            }
        )
    }

    func testMissingOpenAIKeySurfacesDedicatedError() async throws {
        let service = APIService()
        try await XCTAssertThrowsErrorAsync(
            execute: {
                _ = try await service.streamText(
                    provider: .openAI,
                    anthropicKey: "live",
                    openAIKey: "   ",
                    systemPrompt: "sys",
                    userPrompt: "user"
                )
            },
            matches: {
                XCTAssertEqual($0 as? APIServiceError, APIServiceError.missingAPIKey(for: .openAI))
            }
        )
    }

    private func XCTAssertThrowsErrorAsync(
        execute: () async throws -> Void,
        matches: (Error) -> Void,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        do {
            try await execute()
            XCTFail("Expected error", file: file, line: line)
        } catch {
            matches(error)
        }
    }
}
