import Foundation
import XCTest
@testable import LGTVCore

final class MemoryHistoryTests: XCTestCase {
    func testRelaunchAppendsAndRotationIsBounded() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        for i in 0..<100 {
            try MemoryHistory(directory: directory, limit: 48).append(["index": Int64(i)])
        }
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        XCTAssertEqual(files.count, 2)
        var values = [Int]()
        for name in ["memory-previous.jsonl", "memory-history.jsonl"] {
            let data = try Data(contentsOf: directory.appendingPathComponent(name))
            XCTAssertLessThanOrEqual(data.count, 48)
            for line in data.split(separator: 10) {
                let sample = try JSONDecoder().decode([String: Int].self, from: line)
                values.append(try XCTUnwrap(sample["index"]))
            }
        }
        XCTAssertEqual(values, Array((100 - values.count)..<100))
        XCTAssertGreaterThan(values.count, 3)
    }
}
