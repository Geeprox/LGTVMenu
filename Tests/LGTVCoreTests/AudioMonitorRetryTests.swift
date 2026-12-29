import XCTest
@testable import LGTVCore

final class AudioMonitorRetryTests: XCTestCase {
    func testRepeatedShortSessionsBackOffUntilAStableSession() {
        var retry = AudioMonitorRetry()
        XCTAssertEqual([0, 1, 5, 15, 59, 0, 60, 0].map { retry.nextDelay(connectedFor: $0) },
                       [5, 10, 20, 40, 60, 60, 5, 10])
    }

    func testOvernightDisconnectBoundsAttempts() {
        var retry = AudioMonitorRetry()
        var elapsed = 0, attempts = 0
        while elapsed < 24 * 3600 {
            attempts += 1
            elapsed += retry.nextDelay(connectedFor: 0)
        }
        XCTAssertLessThan(attempts, 1450)
    }
}
