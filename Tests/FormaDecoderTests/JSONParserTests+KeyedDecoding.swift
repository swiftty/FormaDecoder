import CoreGraphics
import Testing
@testable import FormaDecoder

private enum Key: String, CodingKey {
    case a
    case b
    case c
    case d
    case e
}

private enum IntKey: Int, CodingKey {
    case one = 1
    case two = 2
}

private struct DecodableObject: Decodable, Equatable {
    var a: Int
    var b: String
    var d: [DecodableObject]

    init(a: Int, b: String, d: [DecodableObject]) {
        self.a = a
        self.b = b
        self.d = d
    }

    init() {
        self.a = 0
        self.b = ""
        self.d = []
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(keyedBy: Key.self) { container throws(DecodingError) in
            try container.decode(
                to: DecodableObject.init,
                (
                    (.a, .decode(Int.self)),
                    (.b, .decode(String.self)),
                    (.d, .decode([DecodableObject].self)),
                ), )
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

private struct IntDictionary: Decodable, Equatable {
    var values: [String: Int]

    init(values: [String: Int]) {
        self.values = values
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self.values = try decoder.decode([String: Int].self)
    }
}

private struct NestedIntDictionary: Decodable, Equatable {
    var values: [String: IntDictionary]

    init(values: [String: IntDictionary]) {
        self.values = values
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self.values = try decoder.decode([String: IntDictionary].self)
    }
}

private func decodeKeyedValue<Key: CodingKey, T>(
    keyedBy type: Key.Type,
    in input: String,
    _ body: (inout AnyKeyedDecodingContainer<Key>) throws -> T,
) throws(DecodingError) -> T {
    let options = JSONDecoder.Options()
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    return try parser.decode(keyedBy: type) {
        (container: inout AnyKeyedDecodingContainer<Key>) throws(DecodingError) -> T in
        do {
            return try body(&container)
        } catch let error as DecodingError {
            throw error
        } catch {
            throw .dataCorrupted(debugDescription: "Unexpected error: \(error)")
        }
    }
}

private func decodeKeyedValue<T>(
    in input: String,
    _ body: (inout AnyKeyedDecodingContainer<Key>) throws -> T,
) throws(DecodingError) -> T {
    try decodeKeyedValue(keyedBy: Key.self, in: input, body)
}

// MARK: - Cases

/// One keyed-decoding case. Decoding and its assertions live in `verify` so that
/// cases with different decoded shapes can share a single parameterized test.
private struct KeyedDecodingCase: Sendable, CustomTestStringConvertible {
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

private enum KeyedDecodingFailure: Sendable, CustomStringConvertible {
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

private func keyedDecodingErrorCase(
    _ name: String,
    input: String,
    expecting failure: KeyedDecodingFailure,
    sourceLocation: SourceLocation = #_sourceLocation,
    _ decode: @escaping @Sendable (inout AnyKeyedDecodingContainer<Key>) throws -> Void,
) -> KeyedDecodingCase {
    KeyedDecodingCase(name) {
        do {
            try decodeKeyedValue(in: input, decode)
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

private let testCases = [
    // MARK: Variadic decode

    KeyedDecodingCase("multiple types") {
        let input = #"{"a": 1, "b": "text", "c": true, "d": 2.5}"#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: Int, b: String, c: Bool, d: Double) in (a, b, c, d) },
                (
                    (.a, .decode(Int.self)),
                    (.b, .decode(String.self)),
                    (.c, .decode(Bool.self)),
                    (.d, .decode(Double.self)),
                ),
            )
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
        #expect(result.2 == true)
        #expect(result.3 == 2.5)
    },

    KeyedDecodingCase("single type") {
        let result = try decodeKeyedValue(in: #"{"a": 42}"#) { container in
            try container.decode(
                to: { (a: Int) in a }, ((.a, .decode(Int.self))),
            )
        }
        #expect(result == 42)
    },

    KeyedDecodingCase("results follow declared order, not JSON order") {
        let input = #"{"d": 4.5, "c": true, "b": "text", "a": 1}"#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: Int, b: String, c: Bool, d: Double) in "\(a)-\(b)-\(c)-\(d)" },
                (
                    (.a, .decode(Int.self)),
                    (.b, .decode(String.self)),
                    (.c, .decode(Bool.self)),
                    (.d, .decode(Double.self)),
                ),
            )
        }
        #expect(result == "1-text-true-4.5")
    },

    KeyedDecodingCase("skips unknown keys") {
        let input = #"""
            {
                "unknown": { "nested": [1, 2, { "x": "y" }] },
                "a": 1,
                "alsoUnknown": [true, null],
                "b": "text"
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: Int, b: String) in (a, b) },
                (
                    (.a, .decode(Int.self)),
                    (.b, .decode(String.self)),
                ),
            )
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
    },

    KeyedDecodingCase("collections") {
        let input = #"""
            {
                "a": [1, 2, 3],
                "b": { "x": 4, "y": 5 },
                "c": null
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: [Int], b: [String: Int], c: Int?) in (a, b, c) },
                (
                    (.a, .decode([Int].self)),
                    (.b, .decode([String: Int].self)),
                    (.c, .decode(Optional<Int>.self)),
                ),
            )
        }
        #expect(result.0 == [1, 2, 3])
        #expect(result.1 == ["x": 4, "y": 5])
        #expect(result.2 == nil)
    },

    KeyedDecodingCase("nested keyed container") {
        let input = #"{"a": {"b": 7, "c": "ignored"}, "b": "outer"}"#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: Int, b: String) in (a, b) },
                (
                    (
                        .a,
                        .decode(keyedBy: Key.self) { container throws(DecodingError) in
                            try container.decode(to: { b in b }, ((.b, .decode(Int.self))))
                        },
                    ),
                    (.b, .decode(String.self)),
                ),
            )
        }
        #expect(result.0 == 7)
        #expect(result.1 == "outer")
    },

    KeyedDecodingCase("JSONDecodable value") {
        let result = try decodeKeyedValue(in: #"{"a": -123}"#) { container in
            try container.decode(
                to: { (a: DecodableInt) in a }, ((.a, .decode(DecodableInt.self))),
            )
        }
        #expect(result == DecodableInt(value: -123))
    },

    KeyedDecodingCase("JSON5") {
        let input = #"""
            {
                // line comment
                'a': 1,
                /* block comment */
                "b": "text",
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: Int, b: String) in (a, b) },
                (
                    (.a, .decode(Int.self)),
                    (.b, .decode(String.self)),
                ),
            )
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
    },

    KeyedDecodingCase("duplicate key keeps the last value") {
        let result = try decodeKeyedValue(in: #"{"a": 1, "a": 2}"#) { container in
            try container.decode(
                to: { (a: Int) in a },
                (.a, .decode(Int.self)),
            )
        }
        #expect(result == 2)
    },

    // MARK: DecodableObject

    KeyedDecodingCase("DecodableObject") {
        let input = #"{"a": {"a": 1, "b": "text", "d": []}}"#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: DecodableObject) in a },
                (.a, .decode(DecodableObject.self)),
            )
        }
        #expect(result == DecodableObject(a: 1, b: "text", d: []))
    },

    KeyedDecodingCase("recursive DecodableObject") {
        let input = #"""
            {
                "a": {
                    "a": 1,
                    "b": "root",
                    "d": [
                        {
                            "a": 2,
                            "b": "child",
                            "d": [
                                { "a": 3, "b": "grandchild", "d": [] }
                            ]
                        },
                        { "a": 4, "b": "child2", "d": [] }
                    ]
                }
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: DecodableObject) in a },
                (.a, .decode(DecodableObject.self)),
            )
        }
        #expect(
            result
                == DecodableObject(
                    a: 1, b: "root",
                    d: [
                        DecodableObject(
                            a: 2, b: "child",
                            d: [
                                DecodableObject(a: 3, b: "grandchild", d: [])
                            ], ),
                        DecodableObject(a: 4, b: "child2", d: []),
                    ], ))
    },

    KeyedDecodingCase("array of DecodableObject") {
        let input = #"""
            {
                "d": [
                    { "a": 1, "b": "one", "d": [] },
                    {
                        "a": 2,
                        "b": "two",
                        "d": [ { "a": 3, "b": "three", "d": [] } ]
                    }
                ]
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (d: [DecodableObject]) in d },
                (.d, .decode([DecodableObject].self)),
            )
        }
        #expect(
            result == [
                DecodableObject(a: 1, b: "one", d: []),
                DecodableObject(
                    a: 2, b: "two",
                    d: [
                        DecodableObject(a: 3, b: "three", d: [])
                    ], ),
            ])
    },

    KeyedDecodingCase("dictionary of DecodableObject") {
        let input = #"""
            {
                "d": {
                    "first": { "a": 1, "b": "one", "d": [] },
                    "second": {
                        "a": 2,
                        "b": "two",
                        "d": [ { "a": 3, "b": "three", "d": [] } ]
                    }
                }
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (d: [String: DecodableObject]) in d },
                (.d, .decode([String: DecodableObject].self)),
            )
        }
        #expect(
            result == [
                "first": DecodableObject(a: 1, b: "one", d: []),
                "second": DecodableObject(
                    a: 2, b: "two",
                    d: [
                        DecodableObject(a: 3, b: "three", d: [])
                    ], ),
            ])
    },

    KeyedDecodingCase("optional DecodableObject") {
        let input = #"""
            {
                "a": null,
                "b": { "a": 5, "b": "value", "d": [] }
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: DecodableObject?, b: DecodableObject?) in (a, b) },
                (
                    (.a, .decode(Optional<DecodableObject>.self)),
                    (.b, .decode(Optional<DecodableObject>.self)),
                ),
            )
        }
        #expect(result.0 == nil)
        #expect(result.1 == DecodableObject(a: 5, b: "value", d: []))
    },

    KeyedDecodingCase("nested keyed container with DecodableObject") {
        let input = #"""
            {
                "a": {
                    "a": 10,
                    "b": "ignored",
                    "d": [ { "a": 11, "b": "deep", "d": [] } ]
                },
                "b": "outer"
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (nested: (a: Int, d: [DecodableObject]), b: String) in (nested.a, nested.d, b) },
                (
                    (
                        .a,
                        .decode(keyedBy: Key.self) { container throws(DecodingError) in
                            try container.decode(
                                to: { (a: Int, d: [DecodableObject]) in (a, d) },
                                (
                                    (.a, .decode(Int.self)),
                                    (.d, .decode([DecodableObject].self)),
                                ),
                            )
                        },
                    ),
                    (.b, .decode(String.self)),
                ),
            )
        }
        #expect(result.0 == 10)
        #expect(result.1 == [DecodableObject(a: 11, b: "deep", d: [])])
        #expect(result.2 == "outer")
    },

    KeyedDecodingCase("duplicate DecodableObject keeps the last value") {
        let input = #"""
            {
                "a": { "a": 1, "b": "first", "d": [] },
                "a": {
                    "a": 2,
                    "b": "second",
                    "d": [ { "a": 3, "b": "nested", "d": [] } ]
                }
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: DecodableObject) in a },
                (.a, .decode(DecodableObject.self)),
            )
        }
        #expect(
            result
                == DecodableObject(
                    a: 2, b: "second",
                    d: [
                        DecodableObject(a: 3, b: "nested", d: [])
                    ], ))
    },

    // MARK: ValueDecoder overloads

    KeyedDecodingCase("primitive types") {
        let input = #"{"a": 1, "b": -2, "c": 3, "d": 1.5, "e": true}"#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: Int8, b: Int16, c: UInt8, d: Float16, e: Bool) in (a, b, c, d, e) },
                (
                    (.a, .decode(Int8.self)),
                    (.b, .decode(Int16.self)),
                    (.c, .decode(UInt8.self)),
                    (.d, .decode(Float16.self)),
                    (.e, .decode(Bool.self)),
                ),
            )
        }
        #expect(result.0 == 1)
        #expect(result.1 == -2)
        #expect(result.2 == 3)
        #expect(result.3 == 1.5)
        #expect(result.4 == true)
    },

    KeyedDecodingCase("KeyValuePairs") {
        let result = try decodeKeyedValue(in: #"{"a": {"x": 1, "y": 2}}"#) { container in
            try container.decode(
                to: { (a: [(String, Int)]) in a },
                (.a, .decode(KeyValuePairs<String, Int>.self)),
            )
        }
        #expect(result.map(\.0) == ["x", "y"])
        #expect(result.map(\.1) == [1, 2])
    },

    KeyedDecodingCase("InlineArray") {
        let result = try decodeKeyedValue(in: #"{"a": [1, 2, 3]}"#) { container in
            try container.decode(
                to: { (a: InlineArray<3, Int>) in a },
                (.a, .decode(InlineArray<3, Int>.self)),
            )
        }
        #expect(result.count == 3)
        #expect(result[0] == 1)
        #expect(result[1] == 2)
        #expect(result[2] == 3)
    },

    KeyedDecodingCase("InlineArray of DecodableObject") {
        let input = #"""
            {
                "d": [
                    { "a": 1, "b": "one", "d": [] },
                    { "a": 2, "b": "two", "d": [ { "a": 3, "b": "three", "d": [] } ] }
                ]
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (d: InlineArray<2, DecodableObject>) in d },
                (.d, .decode(InlineArray<2, DecodableObject>.self)),
            )
        }
        #expect(result[0] == DecodableObject(a: 1, b: "one", d: []))
        #expect(
            result[1]
                == DecodableObject(
                    a: 2, b: "two",
                    d: [
                        DecodableObject(a: 3, b: "three", d: [])
                    ], ))
    },

    KeyedDecodingCase("Int-keyed dictionary") {
        let input = #"""
            {
                "a": {
                    "1": { "a": 1, "b": "one", "d": [] },
                    "2": {
                        "a": 2,
                        "b": "two",
                        "d": [ { "a": 3, "b": "three", "d": [] } ]
                    }
                }
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: [Int: DecodableObject]) in a },
                (.a, .decode([Int: DecodableObject].self)),
            )
        }
        #expect(
            result == [
                1: DecodableObject(a: 1, b: "one", d: []),
                2: DecodableObject(
                    a: 2, b: "two",
                    d: [
                        DecodableObject(a: 3, b: "three", d: [])
                    ], ),
            ])
    },

    KeyedDecodingCase("Int raw value coding keys") {
        let result = try decodeKeyedValue(
            keyedBy: IntKey.self,
            in: #"{"one": "one", "two": "two"}"#,
        ) { container in
            try container.decode(
                to: { (one: String, two: String) in (one, two) },
                (
                    (.one, .decode(String.self)),
                    (.two, .decode(String.self)),
                ),
            )
        }
        #expect(result.0 == "one")
        #expect(result.1 == "two")
    },

    KeyedDecodingCase("custom value decoder") {
        let result = try decodeKeyedValue(in: #"{"a": 21}"#) { container in
            try container.decode(
                to: { (a: Int) in a },
                ((
                    .a,
                    .decode { decoder throws(DecodingError) in
                        try decoder.decode(Int.self) * 2
                    },
                )),
            )
        }
        #expect(result == 42)
    },

    KeyedDecodingCase("escaped key names") {
        let result = try decodeKeyedValue(in: #"{"\u0061": 1, "\u0062": "text"}"#) { container in
            try container.decode(
                to: { (a: Int, b: String) in (a, b) },
                (
                    (.a, .decode(Int.self)),
                    (.b, .decode(String.self)),
                ),
            )
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
    },

    KeyedDecodingCase("empty object") {
        let result = try decodeKeyedValue(in: "{}") { container in
            try container.decode(to: { 42 }, ())
        }
        #expect(result == 42)
    },

    KeyedDecodingCase("skips every unknown value kind") {
        let input = #"""
            {
                "unknownString": "text",
                "unknownNumber": 1,
                "unknownBool": true,
                "unknownNull": null,
                "unknownObject": { "nested": { "deep": [1, 2, 3] } },
                "unknownArray": [ [1], { "x": "y" } ],
                "a": 1
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            try container.decode(
                to: { (a: Int) in a },
                (.a, .decode(Int.self)),
            )
        }
        #expect(result == 1)
    },

    // MARK: Errors

    keyedDecodingErrorCase(
        "type mismatch",
        input: #"{"a": 1, "b": 2}"#,
        expecting: .typeMismatch(expected: "string"),
    ) { container in
        _ = try container.decode(
            to: { (a: Int, b: String) in (a, b) },
            (
                (.a, .decode(Int.self)),
                (.b, .decode(String.self)),
            ),
        )
    },

    keyedDecodingErrorCase(
        "malformed object",
        input: #"{"a": 1 "b": 2}"#,
        expecting: .dataCorrupted,
    ) { container in
        _ = try container.decode(
            to: { (a: Int, b: Int) in (a, b) },
            (
                (.a, .decode(Int.self)),
                (.b, .decode(Int.self)),
            ),
        )
    },

    keyedDecodingErrorCase(
        "empty object",
        input: #"{}"#,
        expecting: .dataCorrupted,
    ) { container in
        _ = try container.decode(
            to: { (a: Int) in a },
            (.a, .decode(Int.self)),
        )
    },

    keyedDecodingErrorCase(
        "non-object input",
        input: "[1, 2]",
        expecting: .dataCorrupted,
    ) { container in
        _ = try container.decode(
            to: { (a: Int) in a },
            (.a, .decode(Int.self)),
        )
    },

    keyedDecodingErrorCase(
        "non-string key",
        input: #"{1: 2}"#,
        expecting: .typeMismatch(expected: "string"),
    ) { container in
        _ = try container.decode(
            to: { (a: Int) in a },
            (.a, .decode(Int.self)),
        )
    },

    keyedDecodingErrorCase(
        "custom value decoder error propagates",
        input: #"{"a": 1}"#,
        expecting: .dataCorrupted,
    ) { container in
        _ = try container.decode(
            to: { (a: Int) in a },
            ((
                .a,
                .decode { _ throws(DecodingError) in
                    throw .dataCorrupted(debugDescription: "custom failure")
                },
            )),
        )
    },

    keyedDecodingErrorCase(
        "InlineArray too short",
        input: #"{"a": [1, 2]}"#,
        expecting: .dataCorrupted,
    ) { container in
        _ = try container.decode(
            to: { (a: InlineArray<3, Int>) in a },
            (.a, .decode(InlineArray<3, Int>.self)),
        )
    },

    keyedDecodingErrorCase(
        "InlineArray too long",
        input: #"{"a": [1, 2, 3, 4]}"#,
        expecting: .dataCorrupted,
    ) { container in
        _ = try container.decode(
            to: { (a: InlineArray<3, Int>) in a },
            (.a, .decode(InlineArray<3, Int>.self)),
        )
    },
]

@Test(arguments: testCases)
private func `test keyed variadic decode`(_ testCase: KeyedDecodingCase) {
    testCase.verify()
}
