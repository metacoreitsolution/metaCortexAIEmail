import Foundation

// MARK: - App Configuration

enum AppConfiguration {
    static let anthropicAPIURL = URL(string: "https://api.anthropic.com/v1/messages")!
    static let openAIChatURL = URL(string: "https://api.openai.com/v1/chat/completions")!

    /// Anthropic model id (Sonnet May 2025 per spec).
    static let anthropicModel = "claude-sonnet-4-20250514"
    static let openAIModel = "gpt-4o"

    /// Free tier generations per UTC day (resets at midnight UTC).
    static let freeTierDailyLimit = 10

    static let subscriptionMonthlyProductID = "com.metacortex.mailai.pro.monthly"
    static let subscriptionYearlyProductID = "com.metacortex.mailai.pro.yearly"

    static var entitlementProID: String { "mailai_pro_active" }

    /// Optional third-party endpoints — leave empty unless you wire SDK keys in target.
    static let posthogAPIKey = ProcessInfo.processInfo.environment["MAILAI_POSTHOG_KEY"] ?? ""
    static let sentryDSN = ProcessInfo.processInfo.environment["MAILAI_SENTRY_DSN"] ?? ""
}
