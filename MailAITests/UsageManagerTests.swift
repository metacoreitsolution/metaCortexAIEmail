import Foundation
@testable import MailAI
import XCTest

final class UsageManagerTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        let suite = "mailai.tests.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
    }

    func testUsageRespectsUTCAnchoredBuckets() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!

        guard let utcAnchor = calendar.date(from: DateComponents(year: 2026, month: 5, day: 3, hour: 12)) else {
            return XCTFail("Missing anchor date")
        }
        guard let nextUtc = calendar.date(byAdding: .day, value: 1, to: utcAnchor) else {
            return XCTFail("Missing rollover date")
        }

        let anchorManager = UsageManager(defaults: defaults, calendar: calendar) { utcAnchor }
        XCTAssertEqual(anchorManager.remainingFreeGenerations(isSubscribed: false), 10)
        XCTAssertNoThrow(try anchorManager.recordGeneration(isSubscribed: false))

        XCTAssertEqual(anchorManager.remainingFreeGenerations(isSubscribed: false), 9)

        let rolloverManager = UsageManager(defaults: defaults, calendar: calendar) { nextUtc }
        XCTAssertEqual(rolloverManager.remainingFreeGenerations(isSubscribed: false), 10)
        XCTAssertNil(rolloverManager.remainingFreeGenerations(isSubscribed: true))
    }

    func testFreeDailyCapSurfacesDedicatedError() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!

        guard let utcDate = calendar.date(from: DateComponents(year: 2026, month: 4, day: 1)) else {
            return XCTFail("Missing date slice")
        }

        let capped = UsageManager(defaults: defaults, calendar: calendar) { utcDate }

        XCTAssertNoThrow(
            try (0 ..< AppConfiguration.freeTierDailyLimit).forEach { _ in
                try capped.recordGeneration(isSubscribed: false)
            }
        )

        XCTAssertThrowsError(try capped.recordGeneration(isSubscribed: false)) { error in
            XCTAssertEqual(error as? UsageManager.UsageError, .dailyLimitReached)
        }

        XCTAssertEqual(capped.remainingFreeGenerations(isSubscribed: false), 0)
    }
}
