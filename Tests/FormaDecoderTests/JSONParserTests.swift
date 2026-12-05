import Testing
import Foundation
@testable import FormaDecoder

// MARK: - Decoded values

/// A decoded value normalized across the parser kinds exercised by these tests.
private enum DecodedValue: Sendable, Equatable, CustomStringConvertible {
    case bool(Bool)
    case string(String)
    case int(Int)
    case uint8(UInt8)
    case double(Double)
    case float(Float)
    case cgFloat(CGFloat)
    case float16(Float16)
    case intArray([Int])
    case boolArray([Bool])
    case intDictionary([String: Int])
    case intKeyDictionary([Int: Int])

    var kind: DecodeKind {
        switch self {
        case .bool: .bool
        case .string: .string
        case .int: .int
        case .uint8: .uint8
        case .double: .double
        case .float: .float
        case .cgFloat: .cgFloat
        case .float16: .float16
        case .intArray: .intArray
        case .boolArray: .boolArray
        case .intDictionary: .intDictionary
        case .intKeyDictionary: .intKeyDictionary
        }
    }

    var description: String {
        switch self {
        case .bool(let value): return "\(value)"
        case .string(let value): return String(reflecting: value)
        case .int(let value): return "\(value)"
        case .uint8(let value): return "\(value)"
        case .double(let value): return "\(value)"
        case .float(let value): return "\(value)"
        case .cgFloat(let value): return "\(value)"
        case .float16(let value): return "\(value)"
        case .intArray(let value): return "\(value)"
        case .boolArray(let value): return "\(value)"
        case .intDictionary(let value): return "\(value)"
        case .intKeyDictionary(let value): return "\(value)"
        }
    }
}

/// A type decoded by `JSONParser.decode`.
private enum DecodeKind: Sendable, CustomStringConvertible {
    case bool
    case string
    case int
    case uint8
    case double
    case float
    case cgFloat
    case float16
    case intArray
    case boolArray
    case intDictionary
    case intKeyDictionary

    var description: String {
        switch self {
        case .bool: return "Bool"
        case .string: return "String"
        case .int: return "Int"
        case .uint8: return "UInt8"
        case .double: return "Double"
        case .float: return "Float"
        case .cgFloat: return "CGFloat"
        case .float16: return "Float16"
        case .intArray: return "[Int]"
        case .boolArray: return "[Bool]"
        case .intDictionary: return "[String: Int]"
        case .intKeyDictionary: return "[Int: Int]"
        }
    }

    func decode(_ input: String) throws(DecodingError) -> DecodedValue {
        let options = JSONDecoder.Options()
        var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
        return try decode(from: &parser)
    }

    func decode(from parser: inout JSONParser) throws(DecodingError) -> DecodedValue {
        switch self {
        case .bool:
            return .bool(try parser.decode(Bool.self))
        case .string:
            return .string(try parser.decode(String.self))
        case .int:
            return .int(try parser.decode(Int.self))
        case .uint8:
            return .uint8(try parser.decode(UInt8.self))
        case .double:
            return .double(try parser.decode(Double.self))
        case .float:
            return .float(try parser.decode(Float.self))
        case .cgFloat:
            return .cgFloat(try parser.decode(CGFloat.self))
        case .float16:
            return .float16(try parser.decode(Float16.self))
        case .intArray:
            return .intArray(try parser.decode([Int].self))
        case .boolArray:
            return .boolArray(try parser.decode([Bool].self))
        case .intDictionary:
            return .intDictionary(try parser.decode([String: Int].self))
        case .intKeyDictionary:
            return .intKeyDictionary(try parser.decode([Int: Int].self))
        }
    }
}

/// An expectation for `DecodeKind.decode`.
private enum DecodeExpectation: Sendable, CustomStringConvertible {
    /// Decodes the expected value.
    case value(DecodedValue)
    /// Throws a type mismatch with the expected type description.
    case typeMismatch(expectedTypeDescription: String)
    /// Throws a data corruption error.
    case dataCorrupted

    var description: String {
        switch self {
        case .value(let value):
            return "value(\(value))"
        case .typeMismatch(let expected):
            return "typeMismatch(\(expected))"
        case .dataCorrupted:
            return "dataCorrupted"
        }
    }
}

private func verifyDecode(
    _ input: String,
    as kind: DecodeKind,
    _ expectation: DecodeExpectation,
    sourceLocation: SourceLocation,
) throws {
    switch expectation {
    case .value(let expected):
        let actual: DecodedValue
        do {
            actual = try kind.decode(input)
        } catch {
            Issue.record(
                "\(kind) failed to decode \(String(reflecting: input)): \(error)",
                sourceLocation: sourceLocation,
            )
            return
        }
        #expect(
            actual == expected,
            "\(kind) decoded \(actual) for \(String(reflecting: input)), expected \(expected)",
            sourceLocation: sourceLocation,
        )

    case .typeMismatch(let expectedTypeDescription):
        do {
            let actual = try kind.decode(input)
            Issue.record(
                "\(kind) decoded \(actual) for \(String(reflecting: input)), expected a type mismatch",
                sourceLocation: sourceLocation,
            )
        } catch {
            guard case .typeMismatch(let expected, _) = error.kind else {
                Issue.record(
                    "\(kind) reported \(error.kind) for \(String(reflecting: input)), expected a type mismatch",
                    sourceLocation: sourceLocation,
                )
                return
            }
            #expect(
                expected == expectedTypeDescription,
                "\(kind) reported a type mismatch for \(String(reflecting: input)) with expected type \(expected), expected \(expectedTypeDescription)",
                sourceLocation: sourceLocation,
            )
        }

    case .dataCorrupted:
        do {
            let actual = try kind.decode(input)
            Issue.record(
                "\(kind) decoded \(actual) for \(String(reflecting: input)), expected a data corruption error",
                sourceLocation: sourceLocation,
            )
        } catch {
            guard case .dataCorrupted = error.kind else {
                Issue.record(
                    "\(kind) reported \(error.kind) for \(String(reflecting: input)), expected a data corruption error",
                    sourceLocation: sourceLocation,
                )
                return
            }
        }
    }
}

private struct DecodeTestArgument: Sendable, CustomTestStringConvertible {
    let kind: DecodeKind
    let input: String
    let expectation: DecodeExpectation
    let sourceLocation: SourceLocation

    var testDescription: String {
        "\(kind), input: \(String(reflecting: input)), expectation: \(expectation)"
    }

    func verify() throws {
        try verifyDecode(input, as: kind, expectation, sourceLocation: sourceLocation)
    }
}

private struct DecodeTestCase: Sendable {
    let kind: DecodeKind
    let input: String
    let expectation: DecodeExpectation
    let sourceLocation: SourceLocation

    private init(
        kind: DecodeKind,
        input: String,
        expectation: DecodeExpectation,
        sourceLocation: SourceLocation,
    ) {
        self.kind = kind
        self.input = input
        self.expectation = expectation
        self.sourceLocation = sourceLocation
    }

    static func value(
        _ input: String,
        _ expected: DecodedValue,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        .init(
            kind: expected.kind,
            input: input,
            expectation: .value(expected),
            sourceLocation: sourceLocation,
        )
    }

    static func typeMismatch(
        _ kind: DecodeKind,
        _ input: String,
        expected: String,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        .init(
            kind: kind,
            input: input,
            expectation: .typeMismatch(expectedTypeDescription: expected),
            sourceLocation: sourceLocation,
        )
    }

    static func dataCorrupted(
        _ kind: DecodeKind,
        _ input: String,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        .init(
            kind: kind,
            input: input,
            expectation: .dataCorrupted,
            sourceLocation: sourceLocation,
        )
    }

    var argument: DecodeTestArgument {
        .init(
            kind: kind,
            input: input,
            expectation: expectation,
            sourceLocation: sourceLocation,
        )
    }
}

// MARK: - decodeNil

/// An expectation for `JSONParser.decodeNil`.
private enum DecodeNilExpectation: Sendable, CustomStringConvertible {
    /// Reports `true`.
    case null
    /// Reports `false` and leaves the following value to be decoded.
    case notNull(followedBy: DecodedValue)

    var description: String {
        switch self {
        case .null:
            return "null"
        case .notNull(let value):
            return "notNull, followed by \(value)"
        }
    }
}

private struct DecodeNilTestArgument: Sendable, CustomTestStringConvertible {
    let input: String
    let expectation: DecodeNilExpectation
    let sourceLocation: SourceLocation

    var testDescription: String {
        "input: \(String(reflecting: input)), expectation: \(expectation)"
    }

    func verify() throws {
        let options = JSONDecoder.Options()
        var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))

        switch expectation {
        case .null:
            #expect(
                try parser.decodeNil(),
                "decodeNil did not report null for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )

        case .notNull(let expected):
            #expect(
                try parser.decodeNil() == false,
                "decodeNil reported null for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            let value = try expected.kind.decode(from: &parser)
            #expect(
                value == expected,
                "decode decoded \(value) after decodeNil for \(String(reflecting: input)), expected \(expected)",
                sourceLocation: sourceLocation,
            )
        }
    }
}

private struct DecodeNilTestCase: Sendable {
    let input: String
    let expectation: DecodeNilExpectation
    let sourceLocation: SourceLocation

    static func null(
        _ input: String,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        .init(input: input, expectation: .null, sourceLocation: sourceLocation)
    }

    static func notNull(
        _ input: String,
        followedBy value: DecodedValue,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        .init(
            input: input,
            expectation: .notNull(followedBy: value),
            sourceLocation: sourceLocation,
        )
    }

    var argument: DecodeNilTestArgument {
        .init(input: input, expectation: expectation, sourceLocation: sourceLocation)
    }
}

// MARK: - Tests

// Each case names the decoded type, the raw JSON input, and the expected result:
// a decoded value, a type mismatch, or a data corruption error.
@Test(
    arguments: ([
        // MARK: Bool

        .value(" true ", .bool(true)),
        .value("false", .bool(false)),

        // MARK: String

        .value(
            " " + #"""
                "Hello\n\"world\"\u0041\uD83C\uDFBC"
                """# + " ",
            .string("Hello\n\"world\"A🎼"),
        ),
        .value(
            #"""
            'Hello \
            world'
            """#,
            .string("Hello world"),
        ),
        .value(
            #"""
            'a\x41\0\v\あb'
            """#,
            .string("aA\u{0}\u{B}あb"),
        ),

        // MARK: Integer

        .value("-123", .int(-123)),
        .value("0x7f", .uint8(127)),

        // MARK: Floating point

        .value("1.5e2", .double(150)),
        .value("-Infinity", .float(-.infinity)),
        .value("0.5", .cgFloat(0.5)),
        .value("0.5", .float16(0.5)),

        // MARK: Array

        .value("[1, 2, 3]", .intArray([1, 2, 3])),
        .value("[]", .intArray([])),
        .value("[1,]", .intArray([1])),
        .value("[ 1 , 2 , 3 ]", .intArray([1, 2, 3])),
        .value("[true, false]", .boolArray([true, false])),

        // MARK: Dictionary

        .value(#"{"a": 1, "b": 2}"#, .intDictionary(["a": 1, "b": 2])),
        .value("{}", .intDictionary([:])),
        .value(#"{"a": 1, "a": 2}"#, .intDictionary(["a": 2])),
        .value(#"{"a": 1,}"#, .intDictionary(["a": 1])),
        .value(#"{ "a" : 1 , "b" : 2 }"#, .intDictionary(["a": 1, "b": 2])),
        .value(#"{"a\nb": 1}"#, .intDictionary(["a\nb": 1])),
        .value(#"{"1": 10, "2": 20}"#, .intKeyDictionary([1: 10, 2: 20])),

        // MARK: Errors

        .typeMismatch(.int, #""value""#, expected: "Int"),
        .dataCorrupted(.uint8, "256"),
        .dataCorrupted(.int, "1.5"),
        .typeMismatch(.intArray, #"["a", 1]"#, expected: "Int"),
        .typeMismatch(.intDictionary, #"{"a": "b"}"#, expected: "Int"),
        .dataCorrupted(.intDictionary, #"{"a" 1}"#),
        .dataCorrupted(.intDictionary, "[1, 2]"),
        .dataCorrupted(.intKeyDictionary, #"{"a": 1}"#),
    ] as [DecodeTestCase]).map(\.argument))
private func `test decode`(_ testCase: DecodeTestArgument) async throws {
    try testCase.verify()
}

@Test(
    arguments: ([
        .null("null"),
        .notNull("1", followedBy: .int(1)),
        .notNull("true", followedBy: .bool(true)),
        .notNull("[1, 2]", followedBy: .intArray([1, 2])),
    ] as [DecodeNilTestCase]).map(\.argument))
private func `test decodeNil`(_ testCase: DecodeNilTestArgument) async throws {
    try testCase.verify()
}

// MARK: - InlineArray

private func decodeInlineArray<let Size: Int, Element>(
    _ input: String,
    as type: InlineArray<Size, Element>.Type,
) throws(DecodingError) -> [Element]
where Element: Decodable, Element.DecodingContext == Void {
    let options = JSONDecoder.Options()
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    let array = try parser.decode(type)
    return (0..<array.count).map { array[$0] }
}

private func verifyDataCorrupted(
    sourceLocation: SourceLocation = #_sourceLocation,
    _ decode: () throws(DecodingError) -> Void,
) {
    do {
        try decode()
        Issue.record("Expected a data corruption error", sourceLocation: sourceLocation)
    } catch {
        guard case .dataCorrupted = error.kind else {
            Issue.record(
                "Expected a data corruption error, received \(error.kind)",
                sourceLocation: sourceLocation,
            )
            return
        }
    }
}

@Test
private func `decode InlineArray`() throws {
    let options = JSONDecoder.Options()

    let three = try decodeInlineArray("[1, 2, 3]", as: InlineArray<3, Int>.self)
    #expect(three == [1, 2, 3])

    let oneWithTrailingComma = try decodeInlineArray("[1,]", as: InlineArray<1, Int>.self)
    #expect(oneWithTrailingComma == [1])

    let empty = try decodeInlineArray("[]", as: InlineArray<0, Int>.self)
    #expect(empty == [])

    let tooFewInput = "[1, 2]"
    var tooFew = JSONParser(state: .init(reader: JSONReader(tooFewInput)), options: Ref(options))
    verifyDataCorrupted { () throws(DecodingError) -> Void in
        _ = try tooFew.decode(InlineArray<3, Int>.self)
    }

    let tooManyInput = "[1, 2, 3, 4]"
    var tooMany = JSONParser(state: .init(reader: JSONReader(tooManyInput)), options: Ref(options))
    verifyDataCorrupted { () throws(DecodingError) -> Void in
        _ = try tooMany.decode(InlineArray<3, Int>.self)
    }

    let emptyForNonEmptyInput = "[]"
    var emptyForNonEmpty = JSONParser(state: .init(reader: JSONReader(emptyForNonEmptyInput)), options: Ref(options))
    verifyDataCorrupted { () throws(DecodingError) -> Void in
        _ = try emptyForNonEmpty.decode(InlineArray<3, Int>.self)
    }

    let notAnArrayInput = "1"
    var notAnArray = JSONParser(state: .init(reader: JSONReader(notAnArrayInput)), options: Ref(options))
    verifyDataCorrupted { () throws(DecodingError) -> Void in
        _ = try notAnArray.decode(InlineArray<1, Int>.self)
    }
}
