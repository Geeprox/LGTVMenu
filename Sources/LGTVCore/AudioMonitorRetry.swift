import Foundation

/// A TV can accept registration and immediately drop its subscriptions.
/// Only a stable session should reset the delay between attempts.
public struct AudioMonitorRetry: Sendable {
    private var seconds = 5
    public init() {}

    public mutating func nextDelay(connectedFor duration: TimeInterval) -> Int {
        if duration >= 60 { seconds = 5 }
        defer { seconds = min(seconds * 2, 60) }
        return seconds
    }
}
