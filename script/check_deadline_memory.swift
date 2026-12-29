import Foundation

// Run separately so the app, XCTest and earlier tests cannot mask growth in peak RSS.
@main
enum DeadlineMemoryCheck {
    static func peakBytes() -> Int {
        var usage = rusage()
        #if os(Linux)
        precondition(getrusage(RUSAGE_SELF.rawValue, &usage) == 0)
        return usage.ru_maxrss * 1024
        #else
        precondition(getrusage(RUSAGE_SELF, &usage) == 0)
        return usage.ru_maxrss
        #endif
    }

    // Model webOS subscription messages that arrive long before the receive timeout.
    static func receiveBatch() async throws {
        for _ in 0..<10_000 {
            let _: Int = try await OperationDeadline.run(seconds: 3600, cancel: {}) {
                $0(.success(1))
            }
        }
        try await Task.sleep(nanoseconds: 50_000_000)
    }

    static func main() async throws {
        try await receiveBatch() // Warm up the Swift and dispatch runtimes.
        let baseline = peakBytes()
        for _ in 0..<10 { try await receiveBatch() }
        let growth = peakBytes() - baseline
        print("100,000 completed audio deadlines, peak RSS growth \(growth) bytes")
        // Allow allocator noise while catching a queued work item per receive.
        if growth >= 32 * 1024 * 1024 {
            print("Completed receive deadlines accumulated in memory")
            exit(1)
        }
    }
}
