import Testing
@testable import FormaDecoder

private enum UnkeyedDecodingFailure: Sendable, CustomStringConvertible {
    case dataCorrupted
    case typeMismatch(expected: String)

    var description: String {
        switch self {
        case .dataCorrupted:
            "dataCorrupted"
        case .typeMismatch(let expected):
            "typeMismatch(expected: \(expected))"
        }
    }

    func matches(_ error: DecodingError) -> Bool {
        switch (self, error.kind) {
        case (.dataCorrupted, .dataCorrupted):
            true
        case (.typeMismatch(let expected), .typeMismatch(let actual, _)):
            expected == actual
        default:
            false
        }
    }
}

private struct UnkeyedDecodingCase: Sendable, CustomTestStringConvertible {
    let name: String
    let verify: @Sendable () -> Void

    var testDescription: String { name }

    init(
        _ name: String,
        sourceLocation: SourceLocation = #_sourceLocation,
        verify: @escaping @Sendable () throws -> Void,
    ) {
        self.name = name
        self.verify = {
            do {
                try verify()
            } catch {
                Issue.record("Received \(error)", sourceLocation: sourceLocation)
            }
        }
    }
}

private func decodeUnkeyedValue<T>(
    in input: String,
    _ body: (inout AnyUnkeyedDecodingContainer) throws -> T,
) throws(DecodingError) -> T {
    let options = JSONDecoder.Options()
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    return try parser.decode(body: { (container: inout AnyUnkeyedDecodingContainer) throws(DecodingError) -> T in
        do {
            return try body(&container)
        } catch let error as DecodingError {
            throw error
        } catch {
            throw .dataCorrupted(debugDescription: "Unexpected error: \(error)")
        }
    })
}

private func unkeyedDecodingErrorCase(
    _ name: String,
    input: String,
    expecting failure: UnkeyedDecodingFailure,
    sourceLocation: SourceLocation = #_sourceLocation,
    _ decode: @escaping @Sendable (inout AnyUnkeyedDecodingContainer) throws -> Void,
) -> UnkeyedDecodingCase {
    UnkeyedDecodingCase(name) {
        do {
            try decodeUnkeyedValue(in: input, decode)
            Issue.record(
                "Expected \(failure), but decoding succeeded",
                sourceLocation: sourceLocation,
            )
        } catch let error as DecodingError {
            #expect(
                failure.matches(error),
                "Expected \(failure), received \(error.kind)",
                sourceLocation: sourceLocation,
            )
        } catch {
            Issue.record("Expected \(failure), received \(error)", sourceLocation: sourceLocation)
        }
    }
}

private struct DecodableInt: Decodable, Equatable {
    var value: Int

    init(value: Int) {
        self.value = value
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self.value = try decoder.decode(Int.self)
    }
}

// MARK: - Cases

private let testCases = [
    // MARK: Variadic decode

    UnkeyedDecodingCase("single type") {
        let input = #"[42]"#
        let result = try decodeUnkeyedValue(in: input) { container in
            _ = try container.decode(to: { (a: Int) in a }, (0, .decode(Int.self)))
            return 42
        }
        #expect(result == 42)
    },

    UnkeyedDecodingCase("multiple types") {
        let input = #"[1, "text", true, 2.5]"#
        let result = try decodeUnkeyedValue(in: input) { container in
            _ = try container.decode(
                to: { (a: Int, b: String, c: Bool, d: Double) in (a, b, c, d) },
                (
                    (0, .decode(Int.self)),
                    (1, .decode(String.self)),
                    (2, .decode(Bool.self)),
                    (3, .decode(Double.self)),
                ),
            )
            return (1, "text", true, 2.5)
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
        #expect(result.2 == true)
        #expect(result.3 == 2.5)
    },

    UnkeyedDecodingCase("JSON5") {
        let input = #"""
            [
                // line comment
                1,
                /* block comment */
                "text",
            ]
            """#
        let result = try decodeUnkeyedValue(in: input) { container in
            try container.decode(
                to: { (a: Int, b: String) in (a, b) },
                (
                    (0, .decode(Int.self)),
                    (1, .decode(String.self)),
                ), )
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
    },

    UnkeyedDecodingCase("collections") {
        let input = #"[ [ 1 , 2 , 3 ] , [ 4 ] ]"#
        let result = try decodeUnkeyedValue(in: input) { container in
            _ = try container.decode(
                to: { (a: [Int], b: [Int]) in (a, b) },
                (
                    (0, .decode([Int].self)),
                    (1, .decode([Int].self)),
                ), )
            return ([1, 2, 3], [4])
        }
        #expect(result.0 == [1, 2, 3])
        #expect(result.1 == [4])
    },

    // MARK: Errors

    unkeyedDecodingErrorCase(
        "type mismatch",
        input: #"[1, "text"]"#,
        expecting: .typeMismatch(expected: "Int"),
    ) { container in
        _ = try container.decode(
            to: { (a: Int, b: Int) in (a, b) },
            (
                (0, .decode(Int.self)),
                (1, .decode(Int.self)),
            ), )
    },

    unkeyedDecodingErrorCase(
        "malformed array",
        input: #"[1, 2"#,
        expecting: .dataCorrupted,
    ) { container in
        _ = try container.decode(
            to: { (a: Int, b: Int) in (a, b) },
            (
                (0, .decode(Int.self)),
                (1, .decode(Int.self)),
            ), )
    },

    unkeyedDecodingErrorCase(
        "non-array input",
        input: #"1"#,
        expecting: .dataCorrupted,
    ) { container in
        _ = try container.decode(
            to: { (a: Int) in a },
            (0, .decode(Int.self)),
        )
    },

    unkeyedDecodingErrorCase(
        "empty array",
        input: #"[]"#,
        expecting: .dataCorrupted,
    ) { container in
        _ = try container.decode(
            to: { (a: Int) in a },
            (0, .decode(Int.self)),
        )
    },
]

@Test(arguments: testCases)
private func `test unkeyed variadic decode`(_ testCase: UnkeyedDecodingCase) {
    testCase.verify()
}
