import Foundation
import XCTest
@testable import FormaDecoder

/// A record decoded by the nested-record benchmark.
private struct BenchmarkRecord: FormaDecoder::Decodable, Swift::Decodable {
    let id: Int
    let name: String
    let isActive: Bool
    let score: Double

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case isActive
        case score
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(keyedBy: CodingKeys.self) { container throws(DecodingError) in
            try container.decode(
                to: BenchmarkRecord.init,
                (
                    (.id, .decode(Int.self)),
                    (.name, .decode(String.self)),
                    (.isActive, .decode(Bool.self)),
                    (.score, .decode(Double.self)),
                ),
            )
        }
    }

    private init(id: Int, name: String, isActive: Bool, score: Double) {
        self.id = id
        self.name = name
        self.isActive = isActive
        self.score = score
    }
}

/// Performance benchmarks for `JSONDecoder`.
///
/// Each benchmark has a `testFoundation...` counterpart that decodes the same
/// fixture with Foundation's `JSONDecoder`, so the two implementations can be
/// compared directly.
///
/// Run only these benchmarks with:
///
///     swift test -c release --filter JSONDecoderPerformanceTests
final class JSONDecoderPerformanceTests: XCTestCase {
    // MARK: - Fixtures

    private static let intArrayElementCount = 10_000
    private static let dictionaryElementCount = 2_000
    private static let recordCount = 100
    private static let stringElementCount = 2_000

    private static let intArrayData = Data(
        ("[" + (0..<intArrayElementCount).map(String.init).joined(separator: ",") + "]").utf8
    )

    private static let intDictionaryData = Data(
        ("{"
            + (0..<dictionaryElementCount)
            .map { "\"key\($0)\":\($0)" }
            .joined(separator: ",") + "}").utf8
    )

    private static let recordArrayData = Data(
        ("["
            + (0..<recordCount)
            .map {
                "{\"id\":\($0),\"name\":\"user\($0)\",\"isActive\":\($0.isMultiple(of: 2)),\"score\":\(Double($0) * 1.5)}"
            }
            .joined(separator: ",") + "]").utf8
    )

    private static let stringArrayData = Data(
        ("["
            + (0..<stringElementCount)
            .map { #""item \#($0): line\nquote\"tab\tunicode \u00E9""# }
            .joined(separator: ",") + "]").utf8
    )

    // MARK: - Benchmarks

    func testDecodeIntArray() {
        let data = Self.intArrayData
        var decodedCount = 0

        measure {
            decodedCount = (try! FormaDecoder.JSONDecoder().decode([Int].self, from: data)).count
        }

        XCTAssertEqual(decodedCount, Self.intArrayElementCount)
    }

    func testDecodeIntDictionary() {
        let data = Self.intDictionaryData
        var decodedCount = 0

        measure {
            decodedCount = (try! FormaDecoder.JSONDecoder().decode([String: Int].self, from: data)).values.count
        }

        XCTAssertEqual(decodedCount, Self.dictionaryElementCount)
    }

    func testDecodeNestedRecords() {
        let data = Self.recordArrayData
        var decodedCount = 0

        // Keyed decoding is comparatively expensive in debug builds, so use fewer iterations.
        let options = XCTMeasureOptions()
        options.iterationCount = 5

        measure(options: options) {
            decodedCount = (try! FormaDecoder.JSONDecoder().decode([BenchmarkRecord].self, from: data)).count
        }

        XCTAssertEqual(decodedCount, Self.recordCount)
    }

    func testDecodeEscapedStrings() {
        let data = Self.stringArrayData
        var decodedCount = 0

        measure {
            decodedCount = (try! FormaDecoder.JSONDecoder().decode([String].self, from: data)).count
        }

        XCTAssertEqual(decodedCount, Self.stringElementCount)
    }

    // MARK: - Foundation baseline

    func testFoundationDecodeIntArray() {
        let data = Self.intArrayData
        var decodedCount = 0

        measure {
            decodedCount = (try! Foundation.JSONDecoder().decode([Int].self, from: data)).count
        }

        XCTAssertEqual(decodedCount, Self.intArrayElementCount)
    }

    func testFoundationDecodeIntDictionary() {
        let data = Self.intDictionaryData
        var decodedCount = 0

        measure {
            decodedCount = (try! Foundation.JSONDecoder().decode([String: Int].self, from: data)).values.count
        }

        XCTAssertEqual(decodedCount, Self.dictionaryElementCount)
    }

    func testFoundationDecodeNestedRecords() {
        let data = Self.recordArrayData
        var decodedCount = 0

        // Keep the iteration count in sync with `testDecodeNestedRecords` so the
        // measurements stay comparable.
        let options = XCTMeasureOptions()
        options.iterationCount = 5

        measure(options: options) {
            decodedCount = (try! Foundation.JSONDecoder().decode([BenchmarkRecord].self, from: data)).count
        }

        XCTAssertEqual(decodedCount, Self.recordCount)
    }

    func testFoundationDecodeEscapedStrings() {
        let data = Self.stringArrayData
        var decodedCount = 0

        measure {
            decodedCount = (try! Foundation.JSONDecoder().decode([String].self, from: data)).count
        }

        XCTAssertEqual(decodedCount, Self.stringElementCount)
    }
}
