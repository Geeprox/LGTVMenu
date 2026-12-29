import Foundation

/// Append only counters and measurements. Keep at most two bounded files
/// across relaunches, with no history held by the running app.
public struct MemoryHistory {
    private let directory: URL
    private let limit: UInt64

    public init(directory: URL, limit: UInt64 = 512 * 1024) {
        self.directory = directory
        self.limit = limit
    }

    public func append(_ counters: [String: Int64]) throws {
        var data = try JSONEncoder().encode(counters)
        data.append(0x0a)
        guard data.count <= limit else { return }
        let current = directory.appendingPathComponent("memory-history.jsonl")
        let previous = directory.appendingPathComponent("memory-previous.jsonl")
        let files = FileManager.default
        if files.fileExists(atPath: current.path) {
            let file = try FileHandle(forWritingTo: current)
            defer { try? file.close() }
            if try file.seekToEnd() <= limit - UInt64(data.count) {
                try file.write(contentsOf: data)
                return
            }
            if rename(current.path, previous.path) != 0 {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
        }
        guard files.createFile(atPath: current.path, contents: data, attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
    }
}
