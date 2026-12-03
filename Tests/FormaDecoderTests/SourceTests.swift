import Testing
@testable import FormaDecoder

@_lifetime(borrow string)
func source(_ string: borrowing String) -> Source {
    Source(string: string)
}

func isEOF(_ string: borrowing String, at cursor: Cursor) -> Bool {
    source(string).isEOF(cursor)
}

func location(_ string: borrowing String, at cursor: Cursor) -> Source.Location {
    source(string).location(at: cursor)
}

@Test
func `test cursor`() {
    #expect(isEOF("a", at: .zero) == false)
    #expect(isEOF("a", at: .zero.incremented()) == true)
    #expect(isEOF("abc", at: .zero.incremented(by: 3)) == true)
}

@Test
func `test checked subscript`() {
    let sourceString = "abc"
    let source = source(sourceString)
    #expect(source[.zero] == UInt8(ascii: "a"))
    #expect(source[.zero.incremented()] == UInt8(ascii: "b"))
    #expect(source[.zero.incremented(by: 2)] == UInt8(ascii: "c"))
    #expect(source[.zero.incremented(by: 3)] == nil)
}

@Test
func `test cursor increment`() {
    var cursor = Cursor.zero
    #expect(cursor == .zero)

    cursor.increment()
    #expect(cursor == .zero.incremented())

    cursor.increment(by: 2)
    #expect(cursor == .zero.incremented(by: 3))
}

@Test
func `test extracting`() {
    func helper(_ input: String, _ range: Range<Cursor>) -> String {
        let source = source(input)
        let partial = source.extracting(unchecked: range)
        return partial.withTemporaryString { str in
            "\(str)"
        }
    }
    func helper(_ input: String, _ range: ClosedRange<Cursor>) -> String {
        let source = source(input)
        let partial = source.extracting(unchecked: range)
        return partial.withTemporaryString { str in
            "\(str)"
        }
    }
    func helper(_ input: String, _ range: PartialRangeFrom<Cursor>) -> String {
        let source = source(input)
        let partial = source.extracting(unchecked: range)
        return partial.withTemporaryString { str in
            "\(str)"
        }
    }

    #expect(helper("abc", Cursor.zero..<Cursor.zero.incremented(by: 3)) == "abc")
    #expect(helper("abc", Cursor.zero...Cursor.zero.incremented(by: 2)) == "abc")
    #expect(helper("abc", Cursor.zero...) == "abc")
    #expect(helper("abc", Cursor.zero.incremented(by: 1)..<Cursor.zero.incremented(by: 3)) == "bc")
    #expect(helper("abc", Cursor.zero.incremented(by: 2)..<Cursor.zero.incremented(by: 3)) == "c")
    #expect(helper("abc", Cursor.zero.incremented(by: 3)..<Cursor.zero.incremented(by: 3)) == "")
}

@Test
func `test cursor access on extracted source starts at zero`() {
    let sourceString = "abcdef"
    let source = source(sourceString)
    // "bcd"
    let partial = source.extracting(
        unchecked: Cursor.zero.incremented(by: 1)..<Cursor.zero.incremented(by: 4)
    )

    #expect(partial[unchecked: .zero] == UInt8(ascii: "b"))
    #expect(partial[unchecked: .zero.incremented()] == UInt8(ascii: "c"))
    #expect(partial[unchecked: .zero.incremented(by: 2)] == UInt8(ascii: "d"))

    #expect(partial.isEOF(.zero) == false)
    #expect(partial.isEOF(.zero.incremented(by: 2)) == false)
    #expect(partial.isEOF(.zero.incremented(by: 3)) == true)

    #expect(partial.starts(with: [UInt8(ascii: "b"), UInt8(ascii: "c")]) == true)
    #expect(partial.starts(with: [UInt8(ascii: "a"), UInt8(ascii: "b")]) == false)

    #expect(partial.withTemporaryString { "\($0)" } == "bcd")
}

@Test
func `test cursor access on extracted source with closed range starts at zero`() {
    let sourceString = "abcdef"
    let source = source(sourceString)
    // "cde"
    let partial = source.extracting(
        unchecked: Cursor.zero.incremented(by: 2)...Cursor.zero.incremented(by: 4)
    )

    #expect(partial[unchecked: .zero] == UInt8(ascii: "c"))
    #expect(partial[unchecked: .zero.incremented(by: 2)] == UInt8(ascii: "e"))
    #expect(partial.isEOF(.zero.incremented(by: 2)) == false)
    #expect(partial.isEOF(.zero.incremented(by: 3)) == true)
    #expect(partial.withTemporaryString { "\($0)" } == "cde")
}

@Test
func `test cursor access on extracted source with partial range from starts at zero`() {
    let sourceString = "abcdef"
    let source = source(sourceString)
    // "def"
    let partial = source.extracting(unchecked: Cursor.zero.incremented(by: 3)...)

    #expect(partial[unchecked: .zero] == UInt8(ascii: "d"))
    #expect(partial[unchecked: .zero.incremented(by: 2)] == UInt8(ascii: "f"))
    #expect(partial.isEOF(.zero.incremented(by: 2)) == false)
    #expect(partial.isEOF(.zero.incremented(by: 3)) == true)
    #expect(partial.withTemporaryString { "\($0)" } == "def")
}

@Test
func `test cursor access on repeatedly extracted source starts at zero`() {
    let sourceString = "abcdef"
    let source = source(sourceString)

    // "bcdef"
    let first = source.extracting(unchecked: Cursor.zero.incremented(by: 1)...)
    // "bcd"
    let second = first.extracting(unchecked: Cursor.zero..<Cursor.zero.incremented(by: 3))
    // "cd"
    let third = second.extracting(unchecked: Cursor.zero.incremented(by: 1)...)

    #expect(first[unchecked: .zero] == UInt8(ascii: "b"))
    #expect(first.isEOF(.zero.incremented(by: 4)) == false)
    #expect(first.isEOF(.zero.incremented(by: 5)) == true)

    #expect(second[unchecked: .zero] == UInt8(ascii: "b"))
    #expect(second[unchecked: .zero.incremented(by: 2)] == UInt8(ascii: "d"))
    #expect(second.isEOF(.zero.incremented(by: 3)) == true)

    #expect(third[unchecked: .zero] == UInt8(ascii: "c"))
    #expect(third[unchecked: .zero.incremented()] == UInt8(ascii: "d"))
    #expect(third.isEOF(.zero.incremented(by: 2)) == true)

    #expect(first.withTemporaryString { "\($0)" } == "bcdef")
    #expect(second.withTemporaryString { "\($0)" } == "bcd")
    #expect(third.withTemporaryString { "\($0)" } == "cd")
}

@Test
func `test extracting clamps subrange to source bounds`() {
    let sourceString = "abc"
    let source = source(sourceString)

    do {
        let partial = source.extracting(
            unchecked: Cursor.zero.incremented()..<Cursor.zero.incremented(by: 10)
        )

        #expect(partial.withTemporaryString { "\($0)" } == "bc")
        #expect(partial[unchecked: .zero] == UInt8(ascii: "b"))
        #expect(partial.isEOF(.zero.incremented()) == false)
        #expect(partial.isEOF(.zero.incremented(by: 2)) == true)
    }
    do {
        let partial = source.extracting(
            unchecked: Cursor.zero.incremented()...Cursor.zero.incremented(by: 10)
        )

        #expect(partial.withTemporaryString { "\($0)" } == "bc")
        #expect(partial[unchecked: .zero] == UInt8(ascii: "b"))
        #expect(partial.isEOF(.zero.incremented(by: 2)) == true)
    }
    do {
        let partial = source.extracting(unchecked: Cursor.zero.incremented(by: 10)...)

        #expect(partial.withTemporaryString { "\($0)" } == "")
        #expect(partial.isEOF(.zero) == true)
    }
    do {
        // Clamping also applies to a source extracted from another source.
        let extracted = source.extracting(unchecked: Cursor.zero.incremented()...)
        let partial = extracted.extracting(unchecked: Cursor.zero.incremented(by: 5)...)

        #expect(partial.withTemporaryString { "\($0)" } == "")
        #expect(partial.isEOF(.zero) == true)
    }
}

@Test
func `test extracted source extracts its own subrange from zero`() {
    let sourceString = "abcdef"
    let source = source(sourceString)
    // "bcdef"
    let partial = source.extracting(unchecked: Cursor.zero.incremented(by: 1)...)
    // "cde"
    let subrange = partial.extracting(
        unchecked: Cursor.zero.incremented()..<Cursor.zero.incremented(by: 4)
    )

    #expect(subrange[unchecked: .zero] == UInt8(ascii: "c"))
    #expect(subrange[unchecked: .zero.incremented(by: 2)] == UInt8(ascii: "e"))
    #expect(subrange.isEOF(.zero.incremented(by: 3)) == true)
    #expect(subrange.withTemporaryString { "\($0)" } == "cde")
}

@Test
func `test location on extracted source starts at one`() {
    let sourceString = "ab\ncd"
    let source = source(sourceString)
    // "\ncd"
    let partial = source.extracting(unchecked: Cursor.zero.incremented(by: 2)...)

    // cursor 0 is before the newline
    #expect(partial.location(at: .zero) == Source.Location(line: 1, column: 1))
    // cursor 1 is after the newline
    #expect(partial.location(at: .zero.incremented()) == Source.Location(line: 2, column: 1))
    // cursor 2 is after 'c'
    #expect(partial.location(at: .zero.incremented(by: 2)) == Source.Location(line: 2, column: 2))
}

@Test
func `test empty source extraction and cursor access`() {
    let srcString = "abcdef"
    let src = source(srcString)
    let empty = src.extracting(unchecked: Cursor.zero.incremented(by: 3)..<Cursor.zero.incremented(by: 3))
    #expect(empty.withTemporaryString { "\($0)" } == "")
    #expect(empty.isEOF(.zero) == true)
    let extractedEmpty = empty.extracting(unchecked: Cursor.zero...)
    #expect(extractedEmpty.withTemporaryString { "\($0)" } == "")
    #expect(extractedEmpty.isEOF(.zero) == true)

    let emptyFromEnd = src.extracting(unchecked: Cursor.zero.incremented(by: 6)...)
    #expect(emptyFromEnd.withTemporaryString { "\($0)" } == "")
    #expect(emptyFromEnd.isEOF(.zero) == true)
}

@Test
func `test location on repeatedly extracted source with CRLF`() {
    let srcString = "a\r\nb\nc\r d"
    let src = source(srcString)
    // "b\nc\r d"
    let first = src.extracting(unchecked: Cursor.zero.incremented(by: 3)...)
    // "c\r d"
    let second = first.extracting(unchecked: Cursor.zero.incremented(by: 2)...)

    // second starts at 'c'
    #expect(second[unchecked: .zero] == UInt8(ascii: "c"))
    // "c\r d" -> location counts from start of second
    // cursor 0 is before 'c'
    #expect(second.location(at: .zero) == Source.Location(line: 1, column: 1))
    // cursor 1 is after 'c'
    #expect(second.location(at: .zero.incremented()) == Source.Location(line: 1, column: 2))
    // cursor 2 is after '\r'
    #expect(second.location(at: .zero.incremented(by: 2)) == Source.Location(line: 2, column: 1))
    // cursor 3 is after ' '
    #expect(second.location(at: .zero.incremented(by: 3)) == Source.Location(line: 2, column: 2))
}

@Test
func `test location is one-based and counts characters`() {
    // "aあ\r\nb🙂c" has byte offsets:
    // a = 0, あ = 1...3, CRLF = 4...5, b = 6, 🙂 = 7...10, c = 11
    let srcString = "aあ\r\nb🙂c"
    let src = source(srcString)

    #expect(src.location(at: .zero) == Source.Location(line: 1, column: 1))
    #expect(src.location(at: .zero.incremented()) == Source.Location(line: 1, column: 2))
    #expect(src.location(at: .zero.incremented(by: 4)) == Source.Location(line: 1, column: 3))
    #expect(src.location(at: .zero.incremented(by: 6)) == Source.Location(line: 2, column: 1))
    #expect(src.location(at: .zero.incremented(by: 7)) == Source.Location(line: 2, column: 2))
    // 🙂 is one character even though it is four UTF-8 bytes.
    #expect(src.location(at: .zero.incremented(by: 11)) == Source.Location(line: 2, column: 3))
    // EOF points one character past 'c'.
    #expect(src.location(at: .zero.incremented(by: 12)) == Source.Location(line: 2, column: 4))
}

@Test
func `test location at end of file is one past the last character`() {
    #expect(location("", at: .zero) == Source.Location(line: 1, column: 1))
    #expect(location("abc", at: .zero.incremented(by: 3)) == Source.Location(line: 1, column: 4))
    #expect(location("abc\n", at: .zero.incremented(by: 4)) == Source.Location(line: 2, column: 1))
}

@Test
func `test location after trailing CR and CRLF`() {
    #expect(location("abc\r", at: .zero.incremented(by: 4)) == Source.Location(line: 2, column: 1))
    #expect(location("abc\r\n", at: .zero.incremented(by: 5)) == Source.Location(line: 2, column: 1))
}

@Test
func `test location inside a multi-byte character reports its start`() {
    let srcString = "aあ"
    let src = source(srcString)

    #expect(src.location(at: .zero.incremented(by: 2)) == Source.Location(line: 1, column: 2))
    #expect(src.location(at: .zero.incremented(by: 3)) == Source.Location(line: 1, column: 2))
}

@Test
func `test withTemporaryString in bounds on extracted source`() {
    let srcString = "0123456789"
    let src = source(srcString)
    let partial = src.extracting(unchecked: Cursor.zero.incremented(by: 2)..<Cursor.zero.incremented(by: 8))
    // "234567"
    #expect(partial.withTemporaryString { "\($0)" } == "234567")
    // extract subrange via withTemporaryString(in:)
    let sub = partial.withTemporaryString(in: Cursor.zero.incremented(by: 1)..<Cursor.zero.incremented(by: 4)) {
        "\($0)"
    }
    #expect(sub == "345")
}

@Test
func `test starts with on repeatedly extracted source`() {
    let srcString = "hello world"
    let src = source(srcString)
    let first = src.extracting(unchecked: Cursor.zero.incremented(by: 6)...)
    // "world"
    #expect(first.starts(with: [UInt8(ascii: "w"), UInt8(ascii: "o")]) == true)
    let second = first.extracting(unchecked: Cursor.zero.incremented(by: 1)..<Cursor.zero.incremented(by: 5))
    // "orl"
    #expect(second.starts(with: []) == true)
    #expect(second.starts(with: [UInt8(ascii: "o"), UInt8(ascii: "r"), UInt8(ascii: "l")]) == true)
    #expect(second.starts(with: [UInt8(ascii: "w")]) == false)
}

@Test
func `test closed range extraction from repeatedly extracted source`() {
    let srcString = "abcdefghij"
    let src = source(srcString)
    let first = src.extracting(unchecked: Cursor.zero.incremented(by: 2)...)
    // "cdefghij"
    let second = first.extracting(unchecked: Cursor.zero.incremented(by: 1)...Cursor.zero.incremented(by: 5))
    // "defgh" (1...5 inclusive = 5 chars)
    #expect(second.withTemporaryString { "\($0)" } == "defgh")
    #expect(second[unchecked: .zero] == UInt8(ascii: "d"))
    #expect(second[unchecked: .zero.incremented(by: 4)] == UInt8(ascii: "h"))
    // second has 5 bytes: d e f g h at 0..4, isEOF at 5
    let eof5 = second.isEOF(.zero.incremented(by: 5))
    #expect(eof5 == true)
    let eof4 = second.isEOF(.zero.incremented(by: 4))
    #expect(eof4 == false)

    let third = second.extracting(unchecked: Cursor.zero.incremented(by: 1)..<Cursor.zero.incremented(by: 3))
    // "ef"
    #expect(third.withTemporaryString { "\($0)" } == "ef")
    #expect(third[unchecked: .zero] == UInt8(ascii: "e"))
}

@Test
func `test cursor access after multiple extracting with mixed range types`() {
    let srcString = "0123456789"
    let src = source(srcString)
    // Range
    let a = src.extracting(unchecked: Cursor.zero.incremented(by: 1)..<Cursor.zero.incremented(by: 7))
    // "123456"
    // ClosedRange
    let b = a.extracting(unchecked: Cursor.zero.incremented(by: 1)...Cursor.zero.incremented(by: 3))
    // "234"
    // PartialRangeFrom
    let c = b.extracting(unchecked: Cursor.zero.incremented(by: 1)...)
    // "34"
    #expect(c.withTemporaryString { "\($0)" } == "34")
    #expect(c[unchecked: .zero] == UInt8(ascii: "3"))
    #expect(c[unchecked: .zero.incremented()] == UInt8(ascii: "4"))
    #expect(c.isEOF(.zero.incremented(by: 2)) == true)

    // isEOF boundaries
    let isEOF0 = c.isEOF(.zero)
    let isEOF1 = c.isEOF(.zero.incremented())
    let isEOF2 = c.isEOF(.zero.incremented(by: 2))
    #expect(!isEOF0)
    #expect(!isEOF1)
    #expect(isEOF2)
}
