import Foundation

// MARK: - Crash Reporting (Sentry placeholder)

enum CrashReportingService {
    static func startIfConfigured() {
        guard !AppConfiguration.sentryDSN.isEmpty else { return }
        // Wire Sentry SDK via SPM in production: SentrySDK.start { options in options.dsn = ... }
        #if DEBUG
        print("[Crash] Sentry DSN present — add Sentry SDK target dependency to enable.")
        #endif
    }
}
