import Foundation

nonisolated(unsafe) var stderr: any TextOutputStream & Sendable = StdErr()

private struct StdErr: Sendable, TextOutputStream {
    func write(_ string: String) {
        FileHandle.standardError.write(string.data(using: .utf8) ?? Data())
    }
}
