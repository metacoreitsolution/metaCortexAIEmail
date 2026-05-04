import Foundation
import SwiftUI

// MARK: - App State

@MainActor
final class AppState: ObservableObject {
    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding = false
    @AppStorage("preferredAIProvider") var preferredAIProviderRaw: String = AIProvider.defaultRaw
    @AppStorage("preferredModelName") var preferredModelName: String = "GPT-4"
    @AppStorage("preferredLanguageISO") var preferredLanguageISO: String = "en"
    @AppStorage("useDarkMode") var useDarkMode = false
    /// Prefer Keychain in production — UserDefaults fallback for prototyping.
    @AppStorage("anthropicApiKey") var anthropicApiKeyStored: String = ""
    @AppStorage("openaiApiKey") var openAiApiKeyStored: String = ""

    var preferredAIProvider: AIProvider {
        get { AIProvider(rawValue: preferredAIProviderRaw) ?? .anthropic }
        set { preferredAIProviderRaw = newValue.rawValue }
    }
}
