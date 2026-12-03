import Testing
import Foundation
@testable import FormaDecoder

private func parseInteger<T: FixedWidthInteger>(
    _ input: String,
    as type: T.Type,
) throws -> (result: JSONReader.IntegerResult<T>, isEOF: Bool, cursor: Cursor) {
    var reader = JSONReader(input)
    let result = try reader.parseInteger(as: type)
    return (result, reader.source.isEOF(reader.cursor), reader.cursor)
}

private enum IntegerKind: Sendable, Hashable, CaseIterable {
    case int8
    case uint8
    case int128
    case uint128

    private func verifyValue(
        _ input: String,
        _ expected: String,
        sourceLocation: SourceLocation,
    ) throws {
        func expectValue<T: FixedWidthInteger>(as type: T.Type) throws {
            let (result, isEOF, _) = try parseInteger(input, as: type)
            guard let expectedValue = T(expected) else {
                Issue.record(
                    "\(type) cannot represent \(String(reflecting: expected))",
                    sourceLocation: sourceLocation,
                )
                return
            }
            #expect(
                result == .value(expectedValue),
                "\(type) failed to parse \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                isEOF,
                "\(type) did not reach EOF after \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        }

        switch self {
        case .int8: try expectValue(as: Int8.self)
        case .uint8: try expectValue(as: UInt8.self)
        case .int128: try expectValue(as: Int128.self)
        case .uint128: try expectValue(as: UInt128.self)
        }
    }

    private func verifyConsumed(
        _ input: String,
        _ expected: String,
        consumed: Int,
        sourceLocation: SourceLocation,
    ) throws {
        func expectConsumed<T: FixedWidthInteger>(as type: T.Type) throws {
            let (result, isEOF, cursor) = try parseInteger(input, as: type)
            guard let expectedValue = T(expected) else {
                Issue.record(
                    "\(type) cannot represent \(String(reflecting: expected))",
                    sourceLocation: sourceLocation,
                )
                return
            }
            #expect(
                result == .value(expectedValue),
                "\(type) failed to parse \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                !isEOF,
                "\(type) reached EOF for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                cursor == Cursor.zero.incremented(by: consumed),
                "\(type) consumed an unexpected amount of input for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        }

        switch self {
        case .int8: try expectConsumed(as: Int8.self)
        case .uint8: try expectConsumed(as: UInt8.self)
        case .int128: try expectConsumed(as: Int128.self)
        case .uint128: try expectConsumed(as: UInt128.self)
        }
    }

    private func verifyOutOfRange(
        _ input: String,
        received: String,
        sourceLocation: SourceLocation,
    ) throws {
        func expectOutOfRange<T: FixedWidthInteger>(as type: T.Type) throws {
            let (result, isEOF, cursor) = try parseInteger(input, as: type)
            #expect(
                result == .outOfRange(received: received),
                "\(type) reported an unexpected range error for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                !isEOF,
                "\(type) reached EOF for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                cursor == .zero,
                "\(type) consumed input for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        }

        switch self {
        case .int8: try expectOutOfRange(as: Int8.self)
        case .uint8: try expectOutOfRange(as: UInt8.self)
        case .int128: try expectOutOfRange(as: Int128.self)
        case .uint128: try expectOutOfRange(as: UInt128.self)
        }
    }

    private func verifyMaybeFloatingPoint(
        _ input: String,
        hint: NumberExpectation.FloatingPointHint?,
        sourceLocation: SourceLocation,
    ) throws {
        func expectMaybeFloatingPoint<T: FixedWidthInteger>(as type: T.Type) throws {
            func expected() -> JSONReader.IntegerResult<T> {
                switch hint {
                case nil:
                    return .maybeFloatingPoint(hint: nil)
                case .infinity(let negative, let consumed):
                    return .maybeFloatingPoint(
                        hint: .infinity(negative: negative, end: .zero.incremented(by: consumed)))
                case .nan(let negative, let consumed):
                    return .maybeFloatingPoint(hint: .nan(negative: negative, end: .zero.incremented(by: consumed)))
                }
            }

            let (result, isEOF, cursor) = try parseInteger(input, as: type)
            #expect(
                result == expected(),
                "\(type) did not defer \(String(reflecting: input)) to floating point parsing",
                sourceLocation: sourceLocation,
            )
            #expect(
                !isEOF,
                "\(type) reached EOF for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                cursor == .zero,
                "\(type) consumed input for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        }

        switch self {
        case .int8: try expectMaybeFloatingPoint(as: Int8.self)
        case .uint8: try expectMaybeFloatingPoint(as: UInt8.self)
        case .int128: try expectMaybeFloatingPoint(as: Int128.self)
        case .uint128: try expectMaybeFloatingPoint(as: UInt128.self)
        }
    }

    private func verifyInvalidInput(
        _ input: String,
        _ annotated: String,
        sourceLocation: SourceLocation,
    ) throws {
        func expectInvalidInput<T: FixedWidthInteger>(as type: T.Type) throws {
            var reader = JSONReader(input)

            let error = #expect(throws: JSONError.self, sourceLocation: sourceLocation) {
                try reader.parseInteger(as: type)
            }
            #expect(
                error?.location == expectedLocation(markedBy: annotated),
                "\(type) reported an unexpected location for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                reader.cursor == .zero,
                "\(type) consumed input for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        }

        switch self {
        case .int8: try expectInvalidInput(as: Int8.self)
        case .uint8: try expectInvalidInput(as: UInt8.self)
        case .int128: try expectInvalidInput(as: Int128.self)
        case .uint128: try expectInvalidInput(as: UInt128.self)
        }
    }
}

private extension IntegerKind {
    func verify(
        _ input: String,
        _ expectation: NumberExpectation,
        sourceLocation: SourceLocation,
    ) throws {
        switch expectation {
        case .value(let expected):
            try verifyValue(input, expected, sourceLocation: sourceLocation)
        case .consumed(let expected, let consumed):
            try verifyConsumed(input, expected, consumed: consumed, sourceLocation: sourceLocation)
        case .outOfRange(let received):
            try verifyOutOfRange(input, received: received, sourceLocation: sourceLocation)
        case .maybeFloatingPoint(let hint):
            try verifyMaybeFloatingPoint(input, hint: hint, sourceLocation: sourceLocation)
        case .nan, .nanConsumed:
            Issue.record(
                "integer parser cannot produce NaN for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        case .error(let annotated):
            try verifyInvalidInput(input, annotated, sourceLocation: sourceLocation)
        }
    }
}

private func parseFloatingPoint<T: BinaryFloatingPoint>(
    _ input: String,
    as type: T.Type,
) throws -> (result: JSONReader.FloatingPointResult<T>, isEOF: Bool, cursor: Cursor) {
    var reader = JSONReader(input)
    let result = try reader.parseFloatingPoint(as: type)
    return (result, reader.source.isEOF(reader.cursor), reader.cursor)
}

private enum FloatingPointKind: String, Sendable, Hashable, CaseIterable {
    case float
    case double
    case cgFloat
    case float16

    private func verifyValue(
        _ input: String,
        _ expected: Double,
        sourceLocation: SourceLocation,
    ) throws {
        func expectValue<T: BinaryFloatingPoint>(as type: T.Type) throws {
            let (result, isEOF, _) = try parseFloatingPoint(input, as: type)
            #expect(
                result == .value(T(expected)),
                "\(type) failed to parse \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                isEOF,
                "\(type) did not reach EOF after \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        }

        switch self {
        case .float: try expectValue(as: Float.self)
        case .double: try expectValue(as: Double.self)
        case .cgFloat: try expectValue(as: CGFloat.self)
        case .float16: try expectValue(as: Float16.self)
        }
    }

    private func verifyConsumed(
        _ input: String,
        _ expected: Double,
        consumed: Int,
        sourceLocation: SourceLocation,
    ) throws {
        func expectConsumed<T: BinaryFloatingPoint>(as type: T.Type) throws {
            let (result, isEOF, cursor) = try parseFloatingPoint(input, as: type)
            #expect(
                result == .value(T(expected)),
                "\(type) failed to parse \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                !isEOF,
                "\(type) reached EOF for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                cursor == Cursor.zero.incremented(by: consumed),
                "\(type) consumed an unexpected amount of input for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        }

        switch self {
        case .float: try expectConsumed(as: Float.self)
        case .double: try expectConsumed(as: Double.self)
        case .cgFloat: try expectConsumed(as: CGFloat.self)
        case .float16: try expectConsumed(as: Float16.self)
        }
    }

    private func verifyOutOfRange(
        _ input: String,
        received: String,
        sourceLocation: SourceLocation,
    ) throws {
        func expectOutOfRange<T: BinaryFloatingPoint>(as type: T.Type) throws {
            let (result, isEOF, cursor) = try parseFloatingPoint(input, as: type)
            #expect(
                result == .outOfRange(received: received),
                "\(type) reported an unexpected range error for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                !isEOF,
                "\(type) reached EOF for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                cursor == .zero,
                "\(type) consumed input for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        }

        switch self {
        case .float: try expectOutOfRange(as: Float.self)
        case .double: try expectOutOfRange(as: Double.self)
        case .cgFloat: try expectOutOfRange(as: CGFloat.self)
        case .float16: try expectOutOfRange(as: Float16.self)
        }
    }

    private func verifyNaN(
        _ input: String,
        consumed: Int? = nil,
        sourceLocation: SourceLocation,
    ) throws {
        func expectNaN<T: BinaryFloatingPoint>(as type: T.Type) throws {
            let (result, isEOF, cursor) = try parseFloatingPoint(input, as: type)
            guard case .value(let value) = result else {
                Issue.record(
                    "\(type) failed to parse \(String(reflecting: input)) as NaN",
                    sourceLocation: sourceLocation,
                )
                return
            }
            #expect(
                value.isNaN,
                "\(type) failed to parse \(String(reflecting: input)) as NaN",
                sourceLocation: sourceLocation,
            )
            if let consumed {
                #expect(
                    cursor == Cursor.zero.incremented(by: consumed),
                    "\(type) consumed an unexpected amount of input for \(String(reflecting: input))",
                    sourceLocation: sourceLocation,
                )
            } else {
                #expect(
                    isEOF,
                    "\(type) did not reach EOF after \(String(reflecting: input))",
                    sourceLocation: sourceLocation,
                )
            }
        }

        switch self {
        case .float: try expectNaN(as: Float.self)
        case .double: try expectNaN(as: Double.self)
        case .cgFloat: try expectNaN(as: CGFloat.self)
        case .float16: try expectNaN(as: Float16.self)
        }
    }

    private func verifyInvalidInput(
        _ input: String,
        _ annotated: String,
        sourceLocation: SourceLocation,
    ) throws {
        func expectInvalidInput<T: BinaryFloatingPoint>(as type: T.Type) throws {
            var reader = JSONReader(input)

            let error = #expect(throws: JSONError.self, sourceLocation: sourceLocation) {
                try reader.parseFloatingPoint(as: type)
            }
            #expect(
                error?.location == expectedLocation(markedBy: annotated),
                "\(type) reported an unexpected location for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
            #expect(
                reader.cursor == .zero,
                "\(type) consumed input for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        }

        switch self {
        case .float: try expectInvalidInput(as: Float.self)
        case .double: try expectInvalidInput(as: Double.self)
        case .cgFloat: try expectInvalidInput(as: CGFloat.self)
        case .float16: try expectInvalidInput(as: Float16.self)
        }
    }
}

private extension FloatingPointKind {
    func verify(
        _ input: String,
        _ expectation: NumberExpectation,
        sourceLocation: SourceLocation,
    ) throws {
        switch expectation {
        case .value(let expected):
            guard let expected = Double(expected) else {
                Issue.record(
                    "floating-point parser cannot interpret \(String(reflecting: expected)) as a number",
                    sourceLocation: sourceLocation,
                )
                return
            }
            try verifyValue(input, expected, sourceLocation: sourceLocation)
        case .consumed(let expected, let consumed):
            guard let expected = Double(expected) else {
                Issue.record(
                    "floating-point parser cannot interpret \(String(reflecting: expected)) as a number",
                    sourceLocation: sourceLocation,
                )
                return
            }
            try verifyConsumed(input, expected, consumed: consumed, sourceLocation: sourceLocation)
        case .outOfRange(let received):
            try verifyOutOfRange(input, received: received, sourceLocation: sourceLocation)
        case .maybeFloatingPoint:
            Issue.record(
                "floating-point parser cannot return maybeFloatingPoint for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        case .nan:
            try verifyNaN(input, sourceLocation: sourceLocation)
        case .nanConsumed(let consumed):
            try verifyNaN(input, consumed: consumed, sourceLocation: sourceLocation)
        case .error(let annotated):
            try verifyInvalidInput(input, annotated, sourceLocation: sourceLocation)
        }
    }
}

private enum BoolExpectation: Sendable, CustomStringConvertible {
    /// Succeeds, leaving the given number of bytes unconsumed.
    case consumed(Bool, Int)
    /// Throws broken JSON at the position marked by `↳` and resets the cursor.
    case error(String)

    var description: String {
        switch self {
        case .consumed(let value, let count):
            return "value(\(value)), consumed: \(count)"
        case .error(let annotated):
            return "error(\(annotated))"
        }
    }
}

private enum NullExpectation: Sendable, CustomStringConvertible {
    /// Succeeds, leaving the given number of bytes unconsumed.
    case consumed(Int)
    /// Throws broken JSON at the position marked by `↳` and resets the cursor.
    case error(String)

    var description: String {
        switch self {
        case .consumed(let count):
            return "consumed: \(count)"
        case .error(let annotated):
            return "error(\(annotated))"
        }
    }
}

private func verifyNull(
    _ input: String,
    _ expectation: NullExpectation,
    sourceLocation: SourceLocation,
) throws {
    var reader = JSONReader(input)

    switch expectation {
    case .consumed(let consumed):
        try reader.parseNull()
        #expect(
            reader.cursor == .zero.incremented(by: consumed),
            "Null consumed an unexpected amount of input for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
    case .error(let annotated):
        let error = #expect(throws: JSONError.self, sourceLocation: sourceLocation) {
            try reader.parseNull()
        }
        #expect(
            error?.location == expectedLocation(markedBy: annotated),
            "Null reported an unexpected location for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            reader.cursor == .zero,
            "Null consumed input for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
    }
}

private func verifyBool(
    _ input: String,
    _ expectation: BoolExpectation,
    sourceLocation: SourceLocation,
) throws {
    var reader = JSONReader(input)

    switch expectation {
    case .consumed(let expected, let consumed):
        let actual = try reader.parseBool()
        #expect(
            actual == expected,
            "Bool failed to parse \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            reader.cursor == .zero.incremented(by: consumed),
            "Bool consumed an unexpected amount of input for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
    case .error(let annotated):
        let error = #expect(throws: JSONError.self, sourceLocation: sourceLocation) {
            try reader.parseBool()
        }
        #expect(
            error?.location == expectedLocation(markedBy: annotated),
            "Bool reported an unexpected location for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            reader.cursor == .zero,
            "Bool consumed input for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
    }
}

/// An expectation shared by integer and floating-point parsers.
private enum NumberExpectation: Sendable, CustomStringConvertible {
    /// Succeeds and consumes the whole input.
    case value(String)
    /// Succeeds, leaving the given number of bytes unconsumed.
    case consumed(String, Int)
    /// Reports `.outOfRange` and resets the cursor.
    case outOfRange(String)
    /// Defers to floating-point parsing and resets the cursor.
    case maybeFloatingPoint(hint: FloatingPointHint?)
    /// Succeeds with NaN.
    case nan
    /// Succeeds with NaN, leaving the given number of bytes unconsumed.
    case nanConsumed(Int)
    /// Throws broken JSON at the position marked by `↳` and resets the cursor.
    case error(String)

    static var maybeFloatingPoint: Self {
        .maybeFloatingPoint(hint: nil)
    }

    var description: String {
        switch self {
        case .value(let value):
            return "value(\(value))"
        case .consumed(let value, let count):
            return "value(\(value)), consumed: \(count)"
        case .outOfRange(let received):
            return "outOfRange(\(received))"
        case .maybeFloatingPoint:
            return "maybeFloatingPoint"
        case .nan:
            return "nan"
        case .nanConsumed(let count):
            return "nan, consumed: \(count)"
        case .error(let annotated):
            return "error(\(annotated))"
        }
    }

    enum FloatingPointHint: Sendable, CustomStringConvertible {
        case infinity(negative: Bool, consumed: Int)
        case nan(negative: Bool, consumed: Int)

        var description: String {
            switch self {
            case .infinity(let negative, _):
                return "\(negative ? "-" : "")infinity"
            case .nan:
                return "nan"
            }
        }
    }
}

private enum ValueParser: Sendable, Hashable, CustomStringConvertible {
    case integer(IntegerKind)
    case floatingPoint(FloatingPointKind)
    case bool
    case null

    var description: String {
        switch self {
        case .integer(let kind):
            return "integer(\(kind))"
        case .floatingPoint(let kind):
            return "floatingPoint(\(kind))"
        case .bool:
            return "bool"
        case .null:
            return "null"
        }
    }
}

private extension ValueParser {
    static let integerParsers: [Self] = IntegerKind.allCases.map(ValueParser.integer)
    static let floatingPointParsers: [Self] = FloatingPointKind.allCases.map(ValueParser.floatingPoint)
    static let numericParsers: [Self] = integerParsers + floatingPointParsers
}

private enum ValueExpectation: Sendable, CustomStringConvertible {
    case number(NumberExpectation)
    case bool(BoolExpectation)
    case null(NullExpectation)

    var description: String {
        switch self {
        case .number(let expectation):
            return expectation.description
        case .bool(let expectation):
            return expectation.description
        case .null(let expectation):
            return expectation.description
        }
    }
}

private extension ValueExpectation {
    /// The expectation after appending a JSON delimiter to `input`.
    ///
    /// A value that consumed the whole input now stops before the delimiter.
    func appendingDelimiter(to input: String) -> ValueExpectation {
        switch self {
        case .number(.value(let value)):
            return .number(.consumed(value, input.utf8.count))
        case .number(.nan):
            return .number(.nanConsumed(input.utf8.count))
        case .number(_), .bool(_), .null(_):
            return self
        }
    }
}

private let valueTestDelimiters = [
    " ", "\t", "\n", "\r", "\u{000B}", "\u{000C}", ",", "]", "}",
    "//", "// comment", "/**/", "/* comment */",
    "\u{00A0}", "\u{1680}", "\u{2000}", "\u{200A}",
    "\u{2028}", "\u{2029}", "\u{202F}", "\u{205F}", "\u{3000}", "\u{FEFF}",
]

private struct ValueTestArgument: Sendable, CustomTestStringConvertible {
    let parser: ValueParser
    let input: String
    let expectation: ValueExpectation
    let sourceLocation: SourceLocation

    var testDescription: String {
        "parser: \(parser), input: \(String(reflecting: input)), expectation: \(expectation)"
    }

    func verify() throws {
        switch (parser, expectation) {
        case (.integer(let kind), .number(let expectation)):
            try kind.verify(input, expectation, sourceLocation: sourceLocation)
        case (.floatingPoint(let kind), .number(let expectation)):
            try kind.verify(input, expectation, sourceLocation: sourceLocation)
        case (.bool, .bool(let expectation)):
            try verifyBool(input, expectation, sourceLocation: sourceLocation)
        case (.null, .null(let expectation)):
            try verifyNull(input, expectation, sourceLocation: sourceLocation)
        default:
            Issue.record(
                "parser and expectation do not match for \(String(reflecting: input))",
                sourceLocation: sourceLocation,
            )
        }
    }
}

private enum ValueTestCase: Sendable {
    case numbers(
        input: String,
        expectations: [ValueParser: NumberExpectation],
        sourceLocation: SourceLocation,
    )
    case bool(input: String, expectation: BoolExpectation, sourceLocation: SourceLocation)
    case null(input: String, expectation: NullExpectation, sourceLocation: SourceLocation)

    /// Uses `expectation` for every numeric kind, replacing the listed parsers with `overrides`.
    static func number(
        _ input: String,
        _ expectation: NumberExpectation,
        overrides: [ValueParser: NumberExpectation] = [:],
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        var expectations = Dictionary(
            uniqueKeysWithValues: ValueParser.numericParsers.map { ($0, expectation) }
        )
        expectations.merge(overrides) { _, override in override }
        return .numbers(
            input: input,
            expectations: expectations,
            sourceLocation: sourceLocation,
        )
    }

    /// Uses one expectation for all integer kinds and another for all floating-point kinds.
    static func number(
        _ input: String,
        integer: NumberExpectation,
        floatingPoint: NumberExpectation,
        overrides: [ValueParser: NumberExpectation] = [:],
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        var expectations = Dictionary(
            uniqueKeysWithValues:
                ValueParser.integerParsers.map { ($0, integer) }
                + ValueParser.floatingPointParsers.map { ($0, floatingPoint) }
        )
        expectations.merge(overrides) { _, override in override }
        return .numbers(
            input: input,
            expectations: expectations,
            sourceLocation: sourceLocation,
        )
    }

    static func boolean(
        _ input: String,
        _ expectation: BoolExpectation,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        .bool(input: input, expectation: expectation, sourceLocation: sourceLocation)
    }

    static func null(
        _ input: String,
        _ expectation: NullExpectation,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        .null(input: input, expectation: expectation, sourceLocation: sourceLocation)
    }

    var arguments: [ValueTestArgument] {
        let base: [ValueTestArgument]
        switch self {
        case .numbers(let input, let expectations, let sourceLocation):
            base = ValueParser.numericParsers.compactMap { parser in
                expectations[parser].map {
                    ValueTestArgument(
                        parser: parser,
                        input: input,
                        expectation: .number($0),
                        sourceLocation: sourceLocation,
                    )
                }
            }
        case .bool(let input, let expectation, let sourceLocation):
            base = [
                ValueTestArgument(
                    parser: .bool,
                    input: input,
                    expectation: .bool(expectation),
                    sourceLocation: sourceLocation,
                )
            ]
        case .null(let input, let expectation, let sourceLocation):
            base = [
                ValueTestArgument(
                    parser: .null,
                    input: input,
                    expectation: .null(expectation),
                    sourceLocation: sourceLocation,
                )
            ]
        }

        return base.flatMap { argument in
            [argument]
                + valueTestDelimiters.map { delimiter in
                    ValueTestArgument(
                        parser: argument.parser,
                        input: argument.input + delimiter,
                        expectation: argument.expectation.appendingDelimiter(to: argument.input),
                        sourceLocation: argument.sourceLocation,
                    )
                }
        }
    }
}

// Each case runs for the relevant parser kinds.
// `input` is the raw JSON value, and `expectation` describes the result:
// value, consumed length, out-of-range, floating-point fallback, NaN, or error position (↳).
// Every input is also run with each JSON delimiter appended (see `valueTestDelimiters`).
private let valueTestCases: [ValueTestCase] = [
    // MARK: Numbers

    // Same outcome for every numeric parser
    .number("0", .value("0")),
    .number("1", .value("1")),
    .number("+1", .value("1")),
    .number("12", .value("12")),
    .number("20", .value("20")),
    .number("127", .value("127")),
    .number("+0", .value("0")),
    .number("+20", .value("20")),
    .number("+127", .value("127")),
    .number("0x0", .value("0")),
    .number("0x1", .value("1")),
    .number("0xf", .value("15")),
    .number("0xF", .value("15")),
    .number("0x10", .value("16")),
    .number("+0x10", .value("16")),
    .number("0x00", .value("0")),
    .number("0X10", .value("16")),
    .number("0x7f", .value("127")),
    .number("0x7F", .value("127")),
    .number("+0x7f", .value("127")),

    // Decimal bounds
    .number(
        "128", .value("128"),
        overrides: [
            .integer(.int8): .outOfRange("128")
        ], ),
    .number(
        "255", .value("255"),
        overrides: [
            .integer(.int8): .outOfRange("255")
        ], ),
    .number(
        "256", .value("256"),
        overrides: [
            .integer(.int8): .outOfRange("256"),
            .integer(.uint8): .outOfRange("256"),
        ], ),
    .number(
        "999999", .value("999999"),
        overrides: [
            .integer(.int8): .outOfRange("999999"),
            .integer(.uint8): .outOfRange("999999"),
            .floatingPoint(.float16): .outOfRange("999999"),
        ], ),
    .number(
        "+128", .value("128"),
        overrides: [
            .integer(.int8): .outOfRange("+128")
        ], ),
    .number(
        "-129", .value("-129"),
        overrides: [
            .integer(.int8): .outOfRange("-129"),
            .integer(.uint8): .outOfRange("-129"),
            .integer(.uint128): .outOfRange("-129"),
        ], ),
    .number(
        "-255", .value("-255"),
        overrides: [
            .integer(.int8): .outOfRange("-255"),
            .integer(.uint8): .outOfRange("-255"),
            .integer(.uint128): .outOfRange("-255"),
        ], ),
    .number(
        "-999999", .value("-999999"),
        overrides: [
            .integer(.int8): .outOfRange("-999999"),
            .integer(.uint8): .outOfRange("-999999"),
            .integer(.uint128): .outOfRange("-999999"),
            .floatingPoint(.float16): .outOfRange("-999999"),
        ], ),
    .number(
        "-1234", .value("-1234"),
        overrides: [
            .integer(.int8): .outOfRange("-1234"),
            .integer(.uint8): .outOfRange("-1234"),
            .integer(.uint128): .outOfRange("-1234"),
        ], ),

    // Negative decimal
    .number("-0", .value("0")),
    .number(
        "-20", .value("-20"),
        overrides: [
            .integer(.uint8): .outOfRange("-20"),
            .integer(.uint128): .outOfRange("-20"),
        ], ),
    .number(
        "-127", .value("-127"),
        overrides: [
            .integer(.uint8): .outOfRange("-127"),
            .integer(.uint128): .outOfRange("-127"),
        ], ),
    .number(
        "-128", .value("-128"),
        overrides: [
            .integer(.uint8): .outOfRange("-128"),
            .integer(.uint128): .outOfRange("-128"),
        ], ),

    // Hexadecimal bounds
    .number(
        "0xff", .value("255"),
        overrides: [
            .integer(.int8): .outOfRange("0xff")
        ], ),
    .number(
        "0xFF", .value("255"),
        overrides: [
            .integer(.int8): .outOfRange("0xFF")
        ], ),
    .number(
        "0Xff", .value("255"),
        overrides: [
            .integer(.int8): .outOfRange("0Xff")
        ], ),
    .number(
        "0XFF", .value("255"),
        overrides: [
            .integer(.int8): .outOfRange("0XFF")
        ], ),
    .number(
        "0x80", .value("128"),
        overrides: [
            .integer(.int8): .outOfRange("0x80")
        ], ),
    .number(
        "0x100", .value("256"),
        overrides: [
            .integer(.int8): .outOfRange("0x100"),
            .integer(.uint8): .outOfRange("0x100"),
        ], ),
    .number(
        "+0x80", .value("128"),
        overrides: [
            .integer(.int8): .outOfRange("+0x80")
        ], ),
    .number(
        "-0x81", .value("-129"),
        overrides: [
            .integer(.int8): .outOfRange("-0x81"),
            .integer(.uint8): .outOfRange("-0x81"),
            .integer(.uint128): .outOfRange("-0x81"),
        ], ),
    .number(
        "-0x100", .value("-256"),
        overrides: [
            .integer(.int8): .outOfRange("-0x100"),
            .integer(.uint8): .outOfRange("-0x100"),
            .integer(.uint128): .outOfRange("-0x100"),
        ], ),
    .number(
        "0x1234", .value("4660"),
        overrides: [
            .integer(.int8): .outOfRange("0x1234"),
            .integer(.uint8): .outOfRange("0x1234"),
        ], ),

    // Negative hexadecimal
    .number("-0x0", .value("0")),
    .number(
        "-0x1", .value("-1"),
        overrides: [
            .integer(.uint8): .outOfRange("-0x1"),
            .integer(.uint128): .outOfRange("-0x1"),
        ], ),
    .number(
        "-0x7f", .value("-127"),
        overrides: [
            .integer(.uint8): .outOfRange("-0x7f"),
            .integer(.uint128): .outOfRange("-0x7f"),
        ], ),
    .number(
        "-0x80", .value("-128"),
        overrides: [
            .integer(.uint8): .outOfRange("-0x80"),
            .integer(.uint128): .outOfRange("-0x80"),
        ], ),
    .number(
        "-0x10", .value("-16"),
        overrides: [
            .integer(.uint8): .outOfRange("-0x10"),
            .integer(.uint128): .outOfRange("-0x10"),
        ], ),
    .number(
        "-0XFF", .value("-255"),
        overrides: [
            .integer(.int8): .outOfRange("-0XFF"),
            .integer(.uint8): .outOfRange("-0XFF"),
            .integer(.uint128): .outOfRange("-0XFF"),
        ], ),
    .number(
        "-0x1234", .value("-4660"),
        overrides: [
            .integer(.int8): .outOfRange("-0x1234"),
            .integer(.uint8): .outOfRange("-0x1234"),
            .integer(.uint128): .outOfRange("-0x1234"),
        ], ),

    // Wide integer bounds
    .number(
        "1000", .value("1000"),
        overrides: [
            .integer(.int8): .outOfRange("1000"),
            .integer(.uint8): .outOfRange("1000"),
        ], ),
    .number(
        "12345678901234567890", .value("12345678901234567890"),
        overrides: [
            .integer(.int8): .outOfRange("12345678901234567890"),
            .integer(.uint8): .outOfRange("12345678901234567890"),
            .floatingPoint(.float16): .outOfRange("12345678901234567890"),
        ], ),
    .number(
        "170141183460469231731687303715884105727",
        .value("170141183460469231731687303715884105727"),
        overrides: [
            .integer(.int8): .outOfRange("170141183460469231731687303715884105727"),
            .integer(.uint8): .outOfRange("170141183460469231731687303715884105727"),
            .floatingPoint(.float16): .outOfRange("170141183460469231731687303715884105727"),
        ],
    ),
    .number(
        "170141183460469231731687303715884105728",
        .value("170141183460469231731687303715884105728"),
        overrides: [
            .integer(.int8): .outOfRange("170141183460469231731687303715884105728"),
            .integer(.uint8): .outOfRange("170141183460469231731687303715884105728"),
            .integer(.int128): .outOfRange("170141183460469231731687303715884105728"),
            .floatingPoint(.float16): .outOfRange("170141183460469231731687303715884105728"),
        ],
    ),
    .number(
        "-170141183460469231731687303715884105728",
        .value("-170141183460469231731687303715884105728"),
        overrides: [
            .integer(.int8): .outOfRange("-170141183460469231731687303715884105728"),
            .integer(.uint8): .outOfRange("-170141183460469231731687303715884105728"),
            .integer(.uint128): .outOfRange("-170141183460469231731687303715884105728"),
            .floatingPoint(.float16): .outOfRange("-170141183460469231731687303715884105728"),
        ],
    ),
    .number(
        "-170141183460469231731687303715884105729",
        integer: .outOfRange("-170141183460469231731687303715884105729"),
        floatingPoint: .value("-170141183460469231731687303715884105729"),
        overrides: [
            .floatingPoint(.float16): .outOfRange("-170141183460469231731687303715884105729")
        ],
    ),
    .number(
        "340282366920938463463374607431768211455",
        .value("340282366920938463463374607431768211455"),
        overrides: [
            .integer(.int8): .outOfRange("340282366920938463463374607431768211455"),
            .integer(.uint8): .outOfRange("340282366920938463463374607431768211455"),
            .integer(.int128): .outOfRange("340282366920938463463374607431768211455"),
            .floatingPoint(.float): .outOfRange("340282366920938463463374607431768211455"),
            .floatingPoint(.float16): .outOfRange("340282366920938463463374607431768211455"),
        ],
    ),
    .number(
        "340282366920938463463374607431768211456",
        integer: .outOfRange("340282366920938463463374607431768211456"),
        floatingPoint: .value("340282366920938463463374607431768211456"),
        overrides: [
            .floatingPoint(.float): .outOfRange("340282366920938463463374607431768211456"),
            .floatingPoint(.float16): .outOfRange("340282366920938463463374607431768211456"),
        ],
    ),
    .number(
        "0x7fffffffffffffffffffffffffffffff",
        .value("170141183460469231731687303715884105727"),
        overrides: [
            .integer(.int8): .outOfRange("0x7fffffffffffffffffffffffffffffff"),
            .integer(.uint8): .outOfRange("0x7fffffffffffffffffffffffffffffff"),
            .floatingPoint(.float16): .outOfRange("0x7fffffffffffffffffffffffffffffff"),
        ],
    ),
    .number(
        "0x80000000000000000000000000000000",
        .value("170141183460469231731687303715884105728"),
        overrides: [
            .integer(.int8): .outOfRange("0x80000000000000000000000000000000"),
            .integer(.uint8): .outOfRange("0x80000000000000000000000000000000"),
            .integer(.int128): .outOfRange("0x80000000000000000000000000000000"),
            .floatingPoint(.float16): .outOfRange("0x80000000000000000000000000000000"),
        ],
    ),
    .number(
        "-0x80000000000000000000000000000000",
        .value("-170141183460469231731687303715884105728"),
        overrides: [
            .integer(.int8): .outOfRange("-0x80000000000000000000000000000000"),
            .integer(.uint8): .outOfRange("-0x80000000000000000000000000000000"),
            .integer(.uint128): .outOfRange("-0x80000000000000000000000000000000"),
            .floatingPoint(.float16): .outOfRange("-0x80000000000000000000000000000000"),
        ],
    ),
    .number(
        "-0x80000000000000000000000000000001",
        integer: .outOfRange("-0x80000000000000000000000000000001"),
        floatingPoint: .value("-170141183460469231731687303715884105729"),
        overrides: [
            .floatingPoint(.float16): .outOfRange("-0x80000000000000000000000000000001")
        ],
    ),
    .number(
        "0xffffffffffffffffffffffffffffffff",
        .value("340282366920938463463374607431768211455"),
        overrides: [
            .integer(.int8): .outOfRange("0xffffffffffffffffffffffffffffffff"),
            .integer(.uint8): .outOfRange("0xffffffffffffffffffffffffffffffff"),
            .integer(.int128): .outOfRange("0xffffffffffffffffffffffffffffffff"),
            .floatingPoint(.float): .outOfRange("0xffffffffffffffffffffffffffffffff"),
            .floatingPoint(.float16): .outOfRange("0xffffffffffffffffffffffffffffffff"),
        ],
    ),
    .number(
        "0x100000000000000000000000000000000",
        integer: .outOfRange("0x100000000000000000000000000000000"),
        floatingPoint: .value("340282366920938463463374607431768211456"),
        overrides: [
            .floatingPoint(.float): .outOfRange("0x100000000000000000000000000000000"),
            .floatingPoint(.float16): .outOfRange("0x100000000000000000000000000000000"),
        ],
    ),

    // Out of range keeps the whole numeric token
    .number(
        "0x100E", .value("4110"),
        overrides: [
            .integer(.int8): .outOfRange("0x100E"),
            .integer(.uint8): .outOfRange("0x100E"),
        ], ),

    // Overflowing integers defer to floating-point parsing
    .number(
        "999999.5", integer: .maybeFloatingPoint, floatingPoint: .value("999999.5"),
        overrides: [
            .floatingPoint(.float16): .outOfRange("999999.5")
        ], ),
    .number(
        "999999.", integer: .maybeFloatingPoint, floatingPoint: .value("999999"),
        overrides: [
            .floatingPoint(.float16): .outOfRange("999999.")
        ], ),
    .number(
        "999999e1", integer: .maybeFloatingPoint, floatingPoint: .value("9999990"),
        overrides: [
            .floatingPoint(.float16): .outOfRange("999999e1")
        ], ),
    .number(
        "999999E1", integer: .maybeFloatingPoint, floatingPoint: .value("9999990"),
        overrides: [
            .floatingPoint(.float16): .outOfRange("999999E1")
        ], ),
    .number("-20.5", integer: .maybeFloatingPoint, floatingPoint: .value("-20.5")),
    .number("-20e1", integer: .maybeFloatingPoint, floatingPoint: .value("-200")),
    .number(
        "170141183460469231731687303715884105728.5",
        integer: .maybeFloatingPoint,
        floatingPoint: .value("170141183460469231731687303715884105728.5"),
        overrides: [
            .floatingPoint(.float16): .outOfRange("170141183460469231731687303715884105728.5")
        ],
    ),
    .number("-1234.5", integer: .maybeFloatingPoint, floatingPoint: .value("-1234.5")),
    .number(
        "-1234e5", integer: .maybeFloatingPoint, floatingPoint: .value("-123400000"),
        overrides: [
            .floatingPoint(.float16): .outOfRange("-1234e5")
        ], ),

    // Floating-point forms
    .number(".", integer: .maybeFloatingPoint, floatingPoint: .error(".↳")),
    .number("+.", integer: .maybeFloatingPoint, floatingPoint: .error("+.↳")),
    .number("-.", integer: .maybeFloatingPoint, floatingPoint: .error("-.↳")),
    .number(".5", integer: .maybeFloatingPoint, floatingPoint: .value("0.5")),
    .number("+.5", integer: .maybeFloatingPoint, floatingPoint: .value("0.5")),
    .number("-.5", integer: .maybeFloatingPoint, floatingPoint: .value("-0.5")),
    .number("0.", integer: .maybeFloatingPoint, floatingPoint: .value("0")),
    .number("0.5", integer: .maybeFloatingPoint, floatingPoint: .value("0.5")),
    .number("+0.5", integer: .maybeFloatingPoint, floatingPoint: .value("0.5")),
    .number("-0.5", integer: .maybeFloatingPoint, floatingPoint: .value("-0.5")),
    .number("+1.5", integer: .maybeFloatingPoint, floatingPoint: .value("1.5")),
    .number("-1.5", integer: .maybeFloatingPoint, floatingPoint: .value("-1.5")),
    .number("0.25", integer: .maybeFloatingPoint, floatingPoint: .value("0.25")),
    .number("1.", integer: .maybeFloatingPoint, floatingPoint: .value("1")),
    .number("1.2", integer: .maybeFloatingPoint, floatingPoint: .value("1.2")),
    .number("1.5", integer: .maybeFloatingPoint, floatingPoint: .value("1.5")),
    .number("1.2.3", integer: .maybeFloatingPoint, floatingPoint: .error("1.2↳.3")),
    .number("1e3", integer: .maybeFloatingPoint, floatingPoint: .value("1000")),
    .number("1E3", integer: .maybeFloatingPoint, floatingPoint: .value("1000")),
    .number("1e+3", integer: .maybeFloatingPoint, floatingPoint: .value("1000")),
    .number("1e-3", integer: .maybeFloatingPoint, floatingPoint: .value("1e-3")),
    .number("2e-3", integer: .maybeFloatingPoint, floatingPoint: .value("2e-3")),
    .number("1.5e2", integer: .maybeFloatingPoint, floatingPoint: .value("1.5e2")),
    .number("1e", integer: .maybeFloatingPoint, floatingPoint: .error("1↳e")),
    .number("1E", integer: .maybeFloatingPoint, floatingPoint: .error("1↳E")),
    .number("1E-3", integer: .maybeFloatingPoint, floatingPoint: .value("0.001")),
    .number(".e3", integer: .maybeFloatingPoint, floatingPoint: .error(".↳e3")),
    .number("e3", integer: .maybeFloatingPoint, floatingPoint: .error("↳e3")),
    .number("E3", integer: .maybeFloatingPoint, floatingPoint: .error("↳E3")),
    .number("-e3", integer: .maybeFloatingPoint, floatingPoint: .error("-↳e3")),
    .number("+e3", integer: .maybeFloatingPoint, floatingPoint: .error("+↳e3")),

    // Floating-point range
    .number(
        "1.5E+10", integer: .maybeFloatingPoint, floatingPoint: .value("1.5e10"),
        overrides: [
            .floatingPoint(.float16): .outOfRange("1.5E+10")
        ], ),
    .number(
        "-6.022e23", integer: .maybeFloatingPoint, floatingPoint: .value("-6.022e23"),
        overrides: [
            .floatingPoint(.float16): .outOfRange("-6.022e23")
        ], ),
    .number("1e9999", integer: .maybeFloatingPoint, floatingPoint: .outOfRange("1e9999")),
    .number("-1e9999", integer: .maybeFloatingPoint, floatingPoint: .outOfRange("-1e9999")),

    // Floating-point precision
    .number("3.141592653589793", integer: .maybeFloatingPoint, floatingPoint: .value("3.141592653589793")),

    // Infinity and NaN
    .number(
        "Infinity",
        integer: .maybeFloatingPoint(hint: .infinity(negative: false, consumed: 8)),
        floatingPoint: .value("Infinity"),
    ),
    .number(
        "+Infinity",
        integer: .maybeFloatingPoint(hint: .infinity(negative: false, consumed: 9)),
        floatingPoint: .value("Infinity"),
    ),
    .number(
        "-Infinity",
        integer: .maybeFloatingPoint(hint: .infinity(negative: true, consumed: 9)),
        floatingPoint: .value("-Infinity"),
    ),
    .number(
        "NaN",
        integer: .maybeFloatingPoint(hint: .nan(negative: false, consumed: 3)),
        floatingPoint: .nan,
    ),
    .number(
        "+NaN",
        integer: .maybeFloatingPoint(hint: .nan(negative: false, consumed: 4)),
        floatingPoint: .nan,
    ),
    .number(
        "-NaN",
        integer: .maybeFloatingPoint(hint: .nan(negative: true, consumed: 4)),
        floatingPoint: .nan,
    ),

    // Invalid numbers
    .number("", .error("↳")),
    .number("abc", .error("↳abc")),
    .number("xyz", .error("↳xyz")),
    .number("x", .error("↳x")),
    .number("true", .error("↳true")),
    .number("false", .error("↳false")),
    .number("null", .error("↳null")),
    .number("infinity", .error("↳infinity")),
    .number("nan", .error("↳nan")),
    .number("Inf", .error("↳Inf")),
    .number("$", .error("↳$")),
    .number(" hello", .error("↳ hello")),
    .number("あ", .error("↳あ")),
    .number("xy", .error("↳xy")),
    .number(" 1", .error("↳ 1")),
    .number("+abc", .error("+↳abc")),
    .number("-abc", .error("-↳abc")),
    .number("+", .error("+↳")),
    .number("-", .error("-↳")),
    .number("++1", .error("+↳+1")),
    .number("--1", .error("-↳-1")),
    .number("-+1", .error("-↳+1")),
    .number("+-1", .error("+↳-1")),
    .number("01", .error("0↳1")),
    .number("00", .error("0↳0")),
    .number("0123", .error("0↳123")),
    .number("0012", .error("0↳012")),
    .number("-01", .error("-0↳1")),
    .number("0x", .error("0x↳")),
    .number("0X", .error("0X↳")),
    .number("0xg", .error("0x↳g")),
    .number("0Xg", .error("0X↳g")),
    .number("0xG", .error("0x↳G")),
    .number("+0x", .error("+0x↳")),
    .number("+0xg", .error("+0x↳g")),
    .number("0xx", .error("0x↳x")),
    .number("0x.1", .error("0x↳.1")),
    .number("0x1.5", .error("0x1↳.5")),
    .number("+0x1.5", .error("+0x1↳.5")),
    .number("0x1g", .error("0x1↳g")),
    .number("0x1p3", .error("0x1↳p3")),
    .number("0x1$", .error("0x1↳$")),
    .number("123g", .error("123↳g")),
    .number("1a", .error("1↳a")),
    .number("1$", .error("1↳$")),
    .number("999999a", .error("999999↳a")),
    .number("+123g", .error("+123↳g")),
    .number("0b1010", .error("0↳b1010")),
    .number("0x1234g", .error("0x1234↳g")),
    .number("1_000", .error("1↳_000")),
    .number("Infinityx", .error("Infinity↳x")),
    .number("NaNx", .error("NaN↳x")),
    .number("..5", integer: .maybeFloatingPoint, floatingPoint: .error(".↳.5")),
    .number("1e+", integer: .maybeFloatingPoint, floatingPoint: .error("1↳e+")),
    .number("1E-", integer: .maybeFloatingPoint, floatingPoint: .error("1↳E-")),
    .number("1..", integer: .maybeFloatingPoint, floatingPoint: .error("1.↳.")),

    // MARK: Bool
    .boolean("true", .consumed(true, 4)),
    .boolean("false", .consumed(false, 5)),
    .boolean("", .error("↳")),
    .boolean("fal", .error("↳fal")),
    .boolean("falsefalse", .error("false↳false")),
    .boolean("True", .error("↳True")),
    .boolean("False", .error("↳False")),
    .boolean("null", .error("↳null")),

    // MARK: Null
    .null("null", .consumed(4)),
    .null("", .error("↳")),
    .null("n", .error("↳n")),
    .null("nu", .error("↳nu")),
    .null("nul", .error("↳nul")),
    .null("Null", .error("↳Null")),
    .null("NULL", .error("↳NULL")),
    .null("nullnull", .error("null↳null")),
    .null("nullx", .error("null↳x")),
    .null("true", .error("↳true")),
]

@Test(arguments: valueTestCases.flatMap(\.arguments))
private func `test parse primitive values`(_ testCase: ValueTestArgument) async throws {
    try testCase.verify()
}
