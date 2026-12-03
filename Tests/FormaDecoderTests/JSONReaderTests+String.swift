import Testing
@testable import FormaDecoder

private func parseString(
    _ input: String,
    sourceLocation: SourceLocation,
) throws -> (result: String, isEOF: Bool, cursor: Cursor) {
    do {
        var reader = JSONReader(input)
        let result = try reader.parseStringValue()
        return (result, reader.source.isEOF(reader.cursor), reader.cursor)
    } catch {
        Issue.record(error, sourceLocation: sourceLocation)
        throw error
    }
}

/// An expectation for string-like token parsers (`parseStringValue` and `parseIdentifierValue`).
///
/// The expected value is fully decoded: escape sequences are replaced by the
/// characters they represent, and line continuations are removed.
private enum StringExpectation: Sendable, CustomStringConvertible {
    /// Succeeds and consumes the whole input.
    case value(String)
    /// Succeeds, leaving the given number of bytes unconsumed.
    case consumed(String, Int)
    /// Throws broken JSON at the position marked by `↳` and resets the cursor.
    case error(String)

    var description: String {
        switch self {
        case .value(let value):
            return "value(\(String(reflecting: value)))"
        case .consumed(let value, let count):
            return "value(\(String(reflecting: value))), consumed: \(count)"
        case .error(let annotated):
            return "error(\(annotated))"
        }
    }
}

private extension StringExpectation {
    /// The expectation after appending a JSON delimiter to `input`.
    ///
    /// A value that consumed the whole input now stops before the delimiter.
    func appendingDelimiter(to input: String) -> StringExpectation {
        switch self {
        case .value(let value):
            return .consumed(value, input.utf8.count)
        case .consumed, .error:
            return self
        }
    }
}

private func verifyString(
    _ input: String,
    _ expectation: StringExpectation,
    sourceLocation: SourceLocation,
) throws {
    switch expectation {
    case .value(let expected):
        let (result, isEOF, _) = try parseString(input, sourceLocation: sourceLocation)
        #expect(
            result == expected,
            "String failed to parse \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            isEOF,
            "String did not reach EOF after \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )

    case .consumed(let expected, let consumed):
        let (result, isEOF, cursor) = try parseString(input, sourceLocation: sourceLocation)
        #expect(
            result == expected,
            "String failed to parse \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            !isEOF,
            "String reached EOF for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            cursor == .zero.incremented(by: consumed),
            "String consumed an unexpected amount of input for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )

    case .error(let annotated):
        var reader = JSONReader(input)
        let error = #expect(throws: JSONError.self, sourceLocation: sourceLocation) {
            try reader.parseString()
        }
        let cursor = reader.cursor
        #expect(
            error?.location == expectedLocation(markedBy: annotated),
            "String reported an unexpected location for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            cursor == .zero,
            "String consumed input for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
    }
}

private let stringTestDelimiters = [
    " ", "\t", "\n", "\r", "\u{000B}", "\u{000C}", ",", "]", "}",
    "//", "// comment", "/**/", "/* comment */",
    "\u{00A0}", "\u{1680}", "\u{2000}", "\u{200A}",
    "\u{2028}", "\u{2029}", "\u{202F}", "\u{205F}", "\u{3000}", "\u{FEFF}",
]

/// Delimiters used for error cases.
///
/// Appending a line terminator to an unterminated string changes which error
/// is reported, so only delimiters that are valid string characters are used.
private let stringTestErrorDelimiters = [" ", "\t", ",", "]", "}"]

private struct StringTestArgument: Sendable, CustomTestStringConvertible {
    let input: String
    let expectation: StringExpectation
    let sourceLocation: SourceLocation

    var testDescription: String {
        "input: \(String(reflecting: input)), expectation: \(expectation)"
    }

    func verify() throws {
        try verifyString(input, expectation, sourceLocation: sourceLocation)
    }
}

private struct StringTestCase: Sendable {
    let input: String
    let expectation: StringExpectation
    let sourceLocation: SourceLocation

    static func string(
        _ input: String,
        _ expectation: StringExpectation,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        .init(input: input, expectation: expectation, sourceLocation: sourceLocation)
    }

    var arguments: [StringTestArgument] {
        let base = StringTestArgument(
            input: input,
            expectation: expectation,
            sourceLocation: sourceLocation,
        )

        let delimiters: [String]
        switch expectation {
        case .value, .consumed:
            delimiters = stringTestDelimiters
        case .error:
            delimiters = stringTestErrorDelimiters
        }

        return [base]
            + delimiters.map { delimiter in
                StringTestArgument(
                    input: input + delimiter,
                    expectation: expectation.appendingDelimiter(to: input),
                    sourceLocation: sourceLocation,
                )
            }
    }
}

private func parseIdentifier(
    _ input: String,
    sourceLocation: SourceLocation,
) throws -> (result: String, isEOF: Bool, cursor: Cursor) {
    do {
        var reader = JSONReader(input)
        let result = try reader.parseIdentifierValue()
        return (result, reader.source.isEOF(reader.cursor), reader.cursor)
    } catch {
        Issue.record(error, sourceLocation: sourceLocation)
        throw error
    }
}

private func verifyIdentifier(
    _ input: String,
    _ expectation: StringExpectation,
    sourceLocation: SourceLocation,
) throws {
    switch expectation {
    case .value(let expected):
        let (result, isEOF, _) = try parseIdentifier(input, sourceLocation: sourceLocation)
        #expect(
            result == expected,
            "Identifier failed to parse \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            isEOF,
            "Identifier did not reach EOF after \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )

    case .consumed(let expected, let consumed):
        let (result, isEOF, cursor) = try parseIdentifier(input, sourceLocation: sourceLocation)
        #expect(
            result == expected,
            "Identifier failed to parse \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            !isEOF,
            "Identifier reached EOF for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            cursor == .zero.incremented(by: consumed),
            "Identifier consumed an unexpected amount of input for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )

    case .error(let annotated):
        var reader = JSONReader(input)
        let error = #expect(throws: JSONError.self, sourceLocation: sourceLocation) {
            try reader.parseIdentifier()
        }
        #expect(
            error?.location == expectedLocation(markedBy: annotated),
            "Identifier reported an unexpected location for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
        #expect(
            reader.cursor == .zero,
            "Identifier consumed input for \(String(reflecting: input))",
            sourceLocation: sourceLocation,
        )
    }
}

/// Delimiters that may follow an identifier. `:` is included because object
/// keys are followed by a key separator.
private let identifierTestDelimiters = stringTestDelimiters + [":"]

private struct IdentifierTestArgument: Sendable, CustomTestStringConvertible {
    let input: String
    let expectation: StringExpectation
    let sourceLocation: SourceLocation

    var testDescription: String {
        "input: \(String(reflecting: input)), expectation: \(expectation)"
    }

    func verify() throws {
        try verifyIdentifier(input, expectation, sourceLocation: sourceLocation)
    }
}

private struct IdentifierTestCase: Sendable {
    let input: String
    let expectation: StringExpectation
    let sourceLocation: SourceLocation

    static func identifier(
        _ input: String,
        _ expectation: StringExpectation,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> Self {
        .init(input: input, expectation: expectation, sourceLocation: sourceLocation)
    }

    var arguments: [IdentifierTestArgument] {
        let base = IdentifierTestArgument(
            input: input,
            expectation: expectation,
            sourceLocation: sourceLocation,
        )

        // Appending a delimiter only affects successful parses. An incomplete
        // escape reports an error relative to EOF, so appending a delimiter
        // would move the reported position.
        guard case .error = expectation else {
            return [base]
                + identifierTestDelimiters.map { delimiter in
                    IdentifierTestArgument(
                        input: input + delimiter,
                        expectation: expectation.appendingDelimiter(to: input),
                        sourceLocation: sourceLocation,
                    )
                }
        }

        return [base]
    }
}

// Each successful case runs with and without each JSON delimiter appended.
// `input` is the raw identifier token, and `expectation` describes the decoded
// value, consumed length, or error position (↳).
private let identifierTestCases =
    ([
        // MARK: ASCII identifiers

        .identifier("a", .value("a")),
        .identifier("A", .value("A")),
        .identifier("abc", .value("abc")),
        .identifier("ABC", .value("ABC")),
        .identifier("aBc123", .value("aBc123")),
        .identifier("$", .value("$")),
        .identifier("_", .value("_")),
        .identifier("$foo", .value("$foo")),
        .identifier("_foo", .value("_foo")),
        .identifier("$$", .value("$$")),
        .identifier("__", .value("__")),
        .identifier("$1", .value("$1")),
        .identifier("_1", .value("_1")),
        .identifier("a$b_c1", .value("a$b_c1")),
        .identifier("true", .value("true")),
        .identifier("false", .value("false")),
        .identifier("null", .value("null")),
        .identifier("Infinity", .value("Infinity")),
        .identifier("NaN", .value("NaN")),

        // MARK: Unicode identifier starts

        .identifier("é", .value("é")),
        .identifier("É", .value("É")),
        .identifier("Ä", .value("Ä")),
        .identifier("こんにちは", .value("こんにちは")),
        .identifier("日本語", .value("日本語")),
        .identifier("αβγ", .value("αβγ")),
        .identifier("aあb", .value("aあb")),
        .identifier("Ⅻ", .value("Ⅻ")),
        .identifier("ǅ", .value("ǅ")),
        .identifier("ʰ", .value("ʰ")),
        .identifier("Ａ", .value("Ａ")),

        // MARK: Unicode identifier parts

        .identifier("a0", .value("a0")),
        .identifier("a\u{0301}", .value("a\u{0301}")),
        .identifier("a\u{0903}", .value("a\u{0903}")),
        .identifier("a\u{0660}", .value("a\u{0660}")),
        .identifier("a\u{203F}", .value("a\u{203F}")),
        .identifier("a\u{200C}b", .value("a\u{200C}b")),
        .identifier("a\u{200D}b", .value("a\u{200D}b")),
        .identifier("a\u{0301}1", .value("a\u{0301}1")),

        // MARK: Escaped identifier characters

        // Escapes are decoded to the characters they represent.
        .identifier(#"\u0041"#, .value("A")),
        .identifier(#"\u005F"#, .value("_")),
        .identifier(#"\u0024"#, .value("$")),
        .identifier(#"\u00E9"#, .value("é")),
        .identifier(#"\u3042"#, .value("あ")),
        .identifier(#"\u216B"#, .value("Ⅻ")),
        .identifier(#"\u01C5"#, .value("ǅ")),
        .identifier(#"\u02B0"#, .value("ʰ")),
        .identifier(#"\u1100"#, .value("\u{1100}")),
        .identifier(#"\u0061bc"#, .value("abc")),
        .identifier(#"\u0041\u0042"#, .value("AB")),
        .identifier(#"a\u0042"#, .value("aB")),
        .identifier(#"a\u005F"#, .value("a_")),
        .identifier(#"a\u0024"#, .value("a$")),
        .identifier(#"a\u00E9"#, .value("aé")),
        .identifier(#"$\u0041"#, .value("$A")),
        .identifier(#"a\u0042\u0043"#, .value("aBC")),

        // Escapes that are identifier parts but not identifier starts are only
        // accepted after the first character.
        .identifier(#"a\u0030"#, .value("a0")),
        .identifier(#"a\u0301"#, .value("a\u{0301}")),
        .identifier(#"a\u0903"#, .value("a\u{0903}")),
        .identifier(#"a\u203F"#, .value("a\u{203F}")),
        .identifier(#"a\u200C"#, .value("a\u{200C}")),
        .identifier(#"a\u200D"#, .value("a\u{200D}")),
        .identifier(#"a\u0030b"#, .value("a0b")),
        .identifier(#"a\u0030\u0301"#, .value("a0\u{0301}")),
        .identifier(#"a\u200C\u200D"#, .value("a\u{200C}\u{200D}")),
        .identifier(#"\u0061\u0030"#, .value("a0")),
        .identifier(#"\u0061\u0301"#, .value("a\u{0301}")),

        // MARK: Token boundaries

        .identifier("a:b", .consumed("a", 1)),
        .identifier("a,b", .consumed("a", 1)),
        .identifier("a]b", .consumed("a", 1)),
        .identifier("a}b", .consumed("a", 1)),
        .identifier("a b", .consumed("a", 1)),
        .identifier("a\tb", .consumed("a", 1)),
        .identifier("a\nb", .consumed("a", 1)),
        .identifier("a\rb", .consumed("a", 1)),
        .identifier("a//b", .consumed("a", 1)),
        .identifier("a/*b*/", .consumed("a", 1)),
        .identifier("abc:1", .consumed("abc", 3)),
        .identifier("abc def", .consumed("abc", 3)),
        .identifier("a\u{00A0}b", .consumed("a", 1)),
        .identifier("a\u{2028}b", .consumed("a", 1)),
        .identifier("a\u{2029}b", .consumed("a", 1)),
        .identifier(#"\u0041:x"#, .consumed("A", 6)),

        // MARK: Invalid starts

        .identifier("", .error("↳")),
        .identifier(" ", .error("↳ ")),
        .identifier(" a", .error("↳ a")),
        .identifier("0", .error("↳0")),
        .identifier("1", .error("↳1")),
        .identifier("123", .error("↳123")),
        .identifier("0abc", .error("↳0abc")),
        .identifier("-a", .error("↳-a")),
        .identifier("+a", .error("↳+a")),
        .identifier(".a", .error("↳.a")),
        .identifier("\"abc\"", .error(#"↳"abc""#)),
        .identifier("'abc'", .error("↳'abc'")),
        .identifier("\\", .error(#"↳\"#)),
        .identifier(#"\x41"#, .error(#"↳\x41"#)),
        .identifier(#"\U0041"#, .error(#"↳\U0041"#)),
        .identifier("😀", .error("↳😀")),
        .identifier("。", .error("↳。")),
        // The marker cannot be placed before a combining mark or a joiner because
        // it would form a single grapheme cluster with it.
        .identifier("\u{0301}", .error("↳")),
        .identifier("\u{200C}", .error("↳")),
        .identifier("\u{200D}", .error("↳")),
        .identifier("\u{203F}", .error("↳\u{203F}")),
        .identifier("\u{00B7}", .error("↳\u{00B7}")),
        .identifier("０", .error("↳０")),
        .identifier("\u{FEFF}a", .error("↳\u{FEFF}a")),
        .identifier("//c", .error("↳//c")),
        .identifier("/*c*/a", .error("↳/*c*/a")),

        // MARK: Invalid trailing characters

        .identifier("a-b", .error("a↳-b")),
        .identifier("a.b", .error("a↳.b")),
        .identifier("a+b", .error("a↳+b")),
        .identifier("a@b", .error("a↳@b")),
        .identifier("a=b", .error("a↳=b")),
        .identifier("a/b", .error("a↳/b")),
        .identifier("a(x)", .error("a↳(x)")),
        .identifier(#"a\b"#, .error(#"a↳\b"#)),
        .identifier("a😀", .error("a↳😀")),
        .identifier("a\u{00B7}b", .error("a↳\u{00B7}b")),
        .identifier("a1.5", .error("a1↳.5")),
        .identifier(#"a\u0041-"#, .error(#"a\u0041↳-"#)),

        // MARK: Invalid escapes

        .identifier(#"\u"#, .error(#"\u↳"#)),
        .identifier(#"\u1"#, .error(#"\u1↳"#)),
        .identifier(#"\u12"#, .error(#"\u12↳"#)),
        .identifier(#"\u123"#, .error(#"\u123↳"#)),
        .identifier(#"\u123G"#, .error(#"\u123↳G"#)),
        .identifier(#"\u12G4"#, .error(#"\u12↳G4"#)),
        .identifier(#"\uZZZZ"#, .error(#"\u↳ZZZZ"#)),
        .identifier(#"\u00G0"#, .error(#"\u00↳G0"#)),
        .identifier(#"\u{1F600}"#, .error(#"\u↳{1F600}"#)),
        .identifier(#"\u0030"#, .error(#"\u↳0030"#)),
        .identifier(#"\u0660"#, .error(#"\u↳0660"#)),
        .identifier(#"\u0301"#, .error(#"\u↳0301"#)),
        .identifier(#"\u0903"#, .error(#"\u↳0903"#)),
        .identifier(#"\u203F"#, .error(#"\u↳203F"#)),
        .identifier(#"\u200C"#, .error(#"\u↳200C"#)),
        .identifier(#"\u200D"#, .error(#"\u↳200D"#)),
        .identifier(#"\uD800"#, .error(#"\u↳D800"#)),
        .identifier(#"\uDFFF"#, .error(#"\u↳DFFF"#)),
        .identifier(#"\uD83C\uDFBC"#, .error(#"\u↳D83C\uDFBC"#)),
        .identifier(#"\u0041-"#, .error(#"\u0041↳-"#)),

        // Escapes that are neither identifier starts nor identifier parts are
        // rejected in either position.
        .identifier(#"a\u0020"#, .error(#"a\u↳0020"#)),
        .identifier(#"a\u002C"#, .error(#"a\u↳002C"#)),
        .identifier(#"a\u002E"#, .error(#"a\u↳002E"#)),
        .identifier(#"a\u003A"#, .error(#"a\u↳003A"#)),
        .identifier(#"a\u005C"#, .error(#"a\u↳005C"#)),
        .identifier(#"a\uFFFF"#, .error(#"a\u↳FFFF"#)),
        .identifier(#"\u0030\u0061"#, .error(#"\u↳0030\u0061"#)),
        .identifier(#"\u0061\u0020"#, .error(#"\u0061\u↳0020"#)),
        .identifier(#"a\u"#, .error(#"a\u↳"#)),
        .identifier(#"a\u12"#, .error(#"a\u12↳"#)),
        .identifier(#"a\u123G"#, .error(#"a\u123↳G"#)),
        .identifier(#"a\uZZZZ"#, .error(#"a\u↳ZZZZ"#)),
        .identifier(#"a\u{1F600}"#, .error(#"a\u↳{1F600}"#)),
        .identifier(#"a\uD800"#, .error(#"a\u↳D800"#)),
        .identifier(#"a\U0041"#, .error(#"a↳\U0041"#)),
    ] as [IdentifierTestCase]).flatMap(\.arguments)
@Test(arguments: identifierTestCases)
private func `test parse identifier`(_ testCase: IdentifierTestArgument) async throws {
    try testCase.verify()
}

// Each case runs with and without each JSON delimiter appended.
// `input` is the raw JSON string token, and `expectation` describes the result:
// value, consumed length, or error position (↳).
private let stringTestCases =
    ([
        // MARK: Double-quoted strings

        .string("\"\"", .value("")),
        .string("\"a\"", .value("a")),
        .string("\"Hello world\"", .value("Hello world")),
        .string("\"Hello 'world'\"", .value("Hello 'world'")),
        .string("\"a'b\"", .value("a'b")),
        .string("\"a,b\"", .value("a,b")),
        .string("\"a]b\"", .value("a]b")),
        .string("\"a}b\"", .value("a}b")),
        .string("\"こんにちは\"", .value("こんにちは")),
        .string("\"😀\"", .value("😀")),
        .string("\"a😀b\"", .value("a😀b")),

        // Escaped quotes and backslashes are decoded.
        .string(#""Hello \"world\"""#, .value(#"Hello "world""#)),
        .string(#""a\\b""#, .value(#"a\b"#)),
        .string(#""a\/b""#, .value("a/b")),
        .string(#""a\'b""#, .value(#"a'b"#)),

        // Other escapes are decoded as well.
        .string(#""a\nb""#, .value("a\nb")),
        .string(#""a\rb""#, .value("a\rb")),
        .string(#""a\tb""#, .value("a\tb")),
        .string(#""a\bb""#, .value("a\u{08}b")),
        .string(#""a\fb""#, .value("a\u{0C}b")),
        .string(#""a\vb""#, .value("a\u{0B}b")),
        .string(#""a\0b""#, .value("a\0b")),
        .string(#""\u0041""#, .value("A")),
        .string(#""\uD83C\uDFBC""#, .value("🎼")),
        .string(#""\x41""#, .value("A")),
        .string(#""a\あb""#, .value("aあb")),

        // A literal tab is allowed inside a string.
        .string("\"a\tb\"", .value("a\tb")),

        // MARK: Single-quoted strings

        .string("''", .value("")),
        .string("'a'", .value("a")),
        .string("'Hello world'", .value("Hello world")),
        .string(#"'Hello "world"'"#, .value(#"Hello "world""#)),
        .string(#"'a"b'"#, .value(#"a"b"#)),
        .string("'a,b'", .value("a,b")),
        .string("'こんにちは'", .value("こんにちは")),
        .string(#"'Hello \'world\''"#, .value(#"Hello 'world'"#)),
        .string(#"'a\\b'"#, .value(#"a\b"#)),
        .string(#"'a\"b'"#, .value(#"a"b"#)),
        .string(#"'a\nb'"#, .value("a\nb")),
        .string("'a\tb'", .value("a\tb")),

        // MARK: Line continuations

        .string(
            #"""
            "Hello \
            world"
            """#,
            .value("Hello world"),
        ),
        .string("\"Hello \\\r\nworld\"", .value("Hello world")),
        .string("\"Hello \\\rworld\"", .value("Hello world")),
        .string(
            #"""
            'Hello \
            world'
            """#,
            .value("Hello world"),
        ),
        .string("'Hello \\\r\nworld'", .value("Hello world")),
        .string(
            #"""
            "a\
            b\
            c"
            """#,
            .value("abc"),
        ),
        .string(
            #"""
            "\
            abc"
            """#,
            .value("abc"),
        ),
        .string(
            #"""
            "abc\
            "
            """#,
            .value("abc"),
        ),
        .string(
            #"""
            "\
            "
            """#,
            .value(""),
        ),
        .string(
            #"""
            "a\
            \
            b"
            """#,
            .value("ab"),
        ),
        .string(
            #"""
            "a\
             b"
            """#,
            .value("a b"),
        ),
        .string("\"a\\\r\n b\"", .value("a b")),
        .string("\"a\\\u{2028}b\"", .value("ab")),
        .string("\"a\\\u{2029}b\"", .value("ab")),

        // U+2028 and U+2029 may also appear unescaped in a string.
        .string("\"a\u{2028}b\"", .value("a\u{2028}b")),
        .string("\"a\u{2029}b\"", .value("a\u{2029}b")),

        // MARK: Unterminated strings

        .string("\"", .error("↳\"")),
        .string("'", .error("↳'")),
        .string(#""abc"#, .error(#"↳"abc"#)),
        .string(#"'abc"#, .error(#"↳'abc"#)),
        .string(#""abc'"#, .error(#"↳"abc'"#)),
        .string(#"'abc""#, .error(#"↳'abc""#)),
        .string(#""abc\"#, .error(#"↳"abc\"#)),
        .string(#""abc\""#, .error(#"↳"abc\""#)),
        .string(
            #"""
            "abc\

            """#,
            .error(
                #"""
                ↳"abc\

                """#
            ),
        ),
        .string(
            #"""
            "abc\
            def
            """#,
            .error(
                #"""
                ↳"abc\
                def
                """#
            ),
        ),

        // MARK: Unescaped line terminators

        .string(
            #"""
            "a
            b"
            """#,
            .error(
                #"""
                "a↳
                b"
                """#
            ),
        ),
        .string("\"a\rb\"", .error("\"a↳\rb\"")),
        .string("\"a\r\nb\"", .error("\"a↳\r\nb\"")),
        .string(
            #"""
            'a
            b'
            """#,
            .error(
                #"""
                'a↳
                b'
                """#
            ),
        ),
        .string(
            #"""
            "a\

            b"
            """#,
            .error(
                #"""
                "a\
                ↳
                b"
                """#
            ),
        ),

        // MARK: Trailing garbage

        .string(#""abc"x"#, .error(#""abc"↳x"#)),
        .string(#"'abc'x"#, .error(#"'abc'↳x"#)),
        .string(#""abc"1"#, .error(#""abc"↳1"#)),
        .string(#""abc"""#, .error(#""abc"↳""#)),
        .string(#""abc"'"#, .error(#""abc"↳'"#)),
        .string(#""abc"\"#, .error(#""abc"↳\"#)),
        .string(#""abc"abc"#, .error(#""abc"↳abc"#)),
        .string(#""abc"$"#, .error(#""abc"↳$"#)),
        .string(#""abc"/"#, .error(#""abc"↳/"#)),
        .string(#""abc"/x"#, .error(#""abc"↳/x"#)),

        // MARK: Invalid escapes

        .string(#""\x""#, .error(#""\x↳""#)),
        .string(#""\xG""#, .error(#""\x↳G""#)),
        .string(#""\x1""#, .error(#""\x1↳""#)),
        .string(#""\x1G""#, .error(#""\x1↳G""#)),
        .string(#""\u""#, .error(#""\u↳""#)),
        .string(#""\u123""#, .error(#""\u123↳""#)),
        .string(#""\uZZZZ""#, .error(#""\u↳ZZZZ""#)),
        .string(#""\u{1F600}""#, .error(#""\u↳{1F600}""#)),
        .string(#""\1""#, .error(#""\↳1""#)),
        .string(#""\9""#, .error(#""\↳9""#)),
        .string(#""\00""#, .error(#""\0↳0""#)),
        .string(#""\01""#, .error(#""\0↳1""#)),

        // MARK: Invalid strings

        .string("", .error("↳")),
        .string(" ", .error("↳ ")),
        .string(#"  "abc""#, .error(#"↳  "abc""#)),
        .string("abc", .error("↳abc")),
        .string("x", .error("↳x")),
        .string("1", .error("↳1")),
        .string("true", .error("↳true")),
        .string("null", .error("↳null")),
        .string(#"\"#, .error(#"↳\"#)),
        .string("あ", .error("↳あ")),
    ] as [StringTestCase]).flatMap(\.arguments)
@Test(arguments: stringTestCases)
private func `test parse string`(_ testCase: StringTestArgument) async throws {
    try testCase.verify()
}
