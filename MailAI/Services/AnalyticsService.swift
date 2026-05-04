import Foundation

// MARK: - Analytics (PostHog optional)

protocol AnalyticsReporting: Sendable {
    func capture(_ event: String, properties: [String: String])
}

final class AnalyticsService: AnalyticsReporting {
    nonisolated static let shared = AnalyticsService()

    private init() {}

    nonisolated func capture(_ event: String, properties: [String: String] = [:]) {
        guard !AppConfiguration.posthogAPIKey.isEmpty else { return }
        // Lightweight server-side-compatible placeholder: integrate PostHog iOS SDK in production.
        #if DEBUG
        print("[Analytics] \(event) \(properties)")
        #endif
    }
}
