import Foundation

// MARK: - Free Tier Usage

struct UsageManager {
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let dateProvider: () -> Date

    init(
        defaults: UserDefaults = .standard,
        calendar: Calendar = Calendar(identifier: .gregorian),
        dateProvider: @escaping () -> Date = { Date() }
    ) {
        self.defaults = defaults
        self.calendar = calendar
        self.dateProvider = dateProvider
    }

    private static let utc: TimeZone = TimeZone(secondsFromGMT: 0)! // swiftlint:disable:this force_unwrapping

    func currentDayKey(for explicitDate: Date? = nil) -> String {
        let source = explicitDate ?? dateProvider()
        var cal = calendar
        cal.timeZone = Self.utc
        let comps = cal.dateComponents([.year, .month, .day], from: source)
        guard let y = comps.year, let m = comps.month, let d = comps.day else { return "" }
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    func consumedToday() -> Int {
        let key = "usage_count_\(currentDayKey())"
        return defaults.integer(forKey: key)
    }

    /// Returns remaining free generations today. `nil` meaning unlimited when `isSubscribed`.
    func remainingFreeGenerations(isSubscribed: Bool) -> Int? {
        guard !isSubscribed else { return nil }
        return max(0, AppConfiguration.freeTierDailyLimit - consumedToday())
    }

    @discardableResult
    func recordGeneration(isSubscribed: Bool) throws -> Bool {
        guard !isSubscribed else { return true }
        let remaining = remainingFreeGenerations(isSubscribed: false) ?? 0
        guard remaining > 0 else {
            throw UsageError.dailyLimitReached
        }
        let key = "usage_count_\(currentDayKey())"
        let next = consumedToday() + 1
        defaults.set(next, forKey: key)
        return true
    }

    enum UsageError: Error {
        case dailyLimitReached
    }
}

extension UsageManager.UsageError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .dailyLimitReached:
            return "Today's free-generation limit reached."
        }
    }
}
