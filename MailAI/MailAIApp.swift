import SwiftUI

// MARK: - App Entry

@main
struct MailAIApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var subscription = SubscriptionManager()
    @StateObject private var historyStore = EmailHistoryStore()

    init() {
        CrashReportingService.startIfConfigured()
    }

    var body: some Scene {
        WindowGroup {
            ContentRootView()
                .environmentObject(appState)
                .environmentObject(subscription)
                .environmentObject(historyStore)
                .preferredColorScheme(appState.useDarkMode ? .dark : .light)
                .task {
                    await subscription.loadProducts()
                    await subscription.refreshSubscriptionStatus()
                }
        }
    }
}
