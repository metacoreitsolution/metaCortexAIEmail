import SwiftUI

// MARK: - Root

struct ContentRootView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var subscription: SubscriptionManager

    var body: some View {
        Group {
            if appState.hasCompletedOnboarding {
                MainTabView()
            } else {
                OnboardingView {
                    appState.hasCompletedOnboarding = true
                }
            }
        }
        .onAppear {
            AnalyticsService.shared.capture("app_launched", properties: [:])
        }
    }
}

#Preview {
    ContentRootView()
        .environmentObject(AppState())
        .environmentObject(SubscriptionManager())
}
