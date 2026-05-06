import Foundation
import SwiftUI
import UIKit

// MARK: - App State

@MainActor
final class AppState: ObservableObject {
    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding = false
    @AppStorage("preferredAIProvider") var preferredAIProviderRaw: String = AIProvider.defaultRaw
    @AppStorage("preferredLanguageISO") var preferredLanguageISO: String = "en"
    @Published var preferredModelName: String {
        didSet { UserDefaults.standard.set(preferredModelName, forKey: "preferredModelName") }
    }
    @Published var useDarkMode = false
    /// Prefer Keychain in production — UserDefaults fallback for prototyping.
    @AppStorage("anthropicApiKey") var anthropicApiKeyStored: String = ""
    @AppStorage("openaiApiKey") var openAiApiKeyStored: String = ""

    init() {
        preferredModelName = UserDefaults.standard.string(forKey: "preferredModelName") ?? "GPT-4"
        useDarkMode = UserDefaults.standard.bool(forKey: "useDarkMode")
        applyInterfaceStyle()
    }

    /// Use this (e.g. from Settings) so persistence and `overrideUserInterfaceStyle` run in the same transaction as the toggle.
    func setDarkModeEnabled(_ enabled: Bool) {
        guard enabled != useDarkMode else { return }
        useDarkMode = enabled
        UserDefaults.standard.set(enabled, forKey: "useDarkMode")
        applyInterfaceStyle()
    }

    var preferredAIProvider: AIProvider {
        get { AIProvider(rawValue: preferredAIProviderRaw) ?? .anthropic }
        set { preferredAIProviderRaw = newValue.rawValue }
    }

    private func applyInterfaceStyle() {
        let style: UIUserInterfaceStyle = useDarkMode ? .dark : .light
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .forEach { $0.overrideUserInterfaceStyle = style }
    }
}
