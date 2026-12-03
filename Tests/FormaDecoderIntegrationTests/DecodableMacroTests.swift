import Foundation
import Testing
@testable public import FormaDecoderMacros

@Decodable
private struct MacroRecord: Equatable {
    var id: Int
    let name: String
    var score: Double
    var tags: [String]
}

@Decodable
private struct MacroEmptyRecord: Equatable {
}

@Decodable
private struct MacroMixedRecord: Equatable {
    var value: Int
    var observed: Int = 0 {
        didSet {}
    }

    var doubled: Int {
        value * 2
    }

    static let ignored = 0
}

@Decodable
private struct MacroInferredRecord: Equatable {
    var value = 10
    var name = "default"
    var enabled = true
}

@Decodable
public struct MacroPublicInferredRecord: Equatable {
    public var value = 10
}

@Decodable
private struct MacroShadowRecord: Equatable {
    var context: Int
    var value: String
    var values: [Int]
    var decoder: Bool
    var container: Double
}

@Decodable
private struct MacroCustomKeyRecord: Equatable {
    var value: Int

    private enum CodingKeys: String, CodingKey {
        case value = "v"
    }
}

private struct MacroContext: ~Copyable {
    var factor: Int
}

private struct MacroContextualValue: Decodable, Equatable {
    typealias DecodingContext = MacroContext

    let value: Int

    init(value: Int) {
        self.value = value
    }

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout MacroContext,
    ) throws(DecodingError) {
        self.value = try decoder.decode(Int.self) * context.factor
    }
}

@Decodable
private struct MacroContextualRecord: Equatable {
    typealias DecodingContext = MacroContext

    let value: MacroContextualValue
    let count: Int
}

private func data(_ json: String) -> Data {
    Data(json.utf8)
}

@Test
private func `decodable macro decodes stored properties`() throws {
    let value = try JSONDecoder().decode(
        MacroRecord.self,
        from: data(#"{"id": 1, "name": "swift", "score": 2.5, "tags": ["a", "b"]}"#),
    )

    #expect(
        value
            == MacroRecord(
                id: 1,
                name: "swift",
                score: 2.5,
                tags: ["a", "b"],
            ))
}

@Test
private func `decodable macro decodes an empty object`() throws {
    let value = try JSONDecoder().decode(MacroEmptyRecord.self, from: data("{}"))
    #expect(value == MacroEmptyRecord())
}

@Test
private func `decodable macro ignores computed and static properties`() throws {
    let value = try JSONDecoder().decode(
        MacroMixedRecord.self,
        from: data(#"{"value": 3, "observed": 4}"#),
    )

    #expect(value == MacroMixedRecord(value: 3, observed: 4))
}

@Test
private func `decodable macro infers types from default values`() throws {
    let value = try JSONDecoder().decode(
        MacroInferredRecord.self,
        from: data(#"{"value": 20, "name": "swift", "enabled": false}"#),
    )

    #expect(
        value
            == MacroInferredRecord(
                value: 20,
                name: "swift",
                enabled: false,
            ))
}

@Test
private func `decodable macro infers types for public structures`() throws {
    let value = try JSONDecoder().decode(
        MacroPublicInferredRecord.self,
        from: data(#"{"value": 42}"#),
    )

    #expect(value.value == 42)
}

@Test
private func `decodable macro does not capture generated local names`() throws {
    let value = try JSONDecoder().decode(
        MacroShadowRecord.self,
        from: data(#"{"context": 1, "value": "a", "values": [2], "decoder": true, "container": 3.5}"#),
    )

    #expect(
        value
            == MacroShadowRecord(
                context: 1,
                value: "a",
                values: [2],
                decoder: true,
                container: 3.5,
            ))
}

@Test
private func `decodable macro uses an existing CodingKeys enum`() throws {
    let value = try JSONDecoder().decode(
        MacroCustomKeyRecord.self,
        from: data(#"{"v": 7}"#),
    )

    #expect(value == MacroCustomKeyRecord(value: 7))
}

@Test
private func `decodable macro passes the decoding context to properties`() throws {
    var context = MacroContext(factor: 4)

    let value = try JSONDecoder().decode(
        MacroContextualRecord.self,
        from: data(#"{"value": 3, "count": 5}"#),
        with: &context,
    )

    #expect(
        value
            == MacroContextualRecord(
                value: MacroContextualValue(value: 12),
                count: 5,
            ))
}

@Test
private func `decodable macro reports a missing key`() throws {
    do {
        _ = try JSONDecoder().decode(
            MacroRecord.self,
            from: data(#"{"id": 1, "name": "swift", "score": 2.5}"#),
        )
        Issue.record("Expected a data corruption error")
    } catch {
        guard case .dataCorrupted = (error as DecodingError).kind else {
            Issue.record("Expected a data corruption error, received \(error)")
            return
        }
    }
}
