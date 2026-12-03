extension Source {
    @inlinable
    @inline(__always)
    subscript(scalar cursor: Cursor, offset offset: Int = 0) -> Unicode.Scalar? {
        guard let first = self[cursor, offset: offset] else { return nil }

        // ascii range
        if _fastPath((0x00...0x7F) ~= first) {
            return UnicodeScalar(first)
        }

        switch first {
        case 0xC2...0xDF:
            // U+0080...U+07FF: two bytes, one continuation byte.
            guard let b1 = self[cursor, offset: offset + 1] else { return nil }

            guard b1 & 0xC0 == 0x80 else {
                return nil
            }

            let value =
                (UInt32(first & 0x1F) << 6)
                | UInt32(b1 & 0x3F)

            return Unicode.Scalar(value)

        case 0xE0...0xEF:
            // U+0800...U+FFFF: three bytes, two continuation bytes.
            guard let b1 = self[cursor, offset: offset + 1] else { return nil }
            guard let b2 = self[cursor, offset: offset + 2] else { return nil }

            guard b1 & 0xC0 == 0x80 else {
                return nil
            }
            guard b2 & 0xC0 == 0x80 else {
                return nil
            }

            // Reject overlong encodings and UTF-16 surrogate halves.
            if (first == 0xE0 && b1 < 0xA0) || (first == 0xED && b1 >= 0xA0) {
                return nil
            }

            let value =
                (UInt32(first & 0x0F) << 12)
                | (UInt32(b1 & 0x3F) << 6)
                | UInt32(b2 & 0x3F)

            return Unicode.Scalar(value)

        case 0xF0...0xF4:
            // U+10000...U+10FFFF: four bytes, three continuation bytes.
            guard let b1 = self[cursor, offset: offset + 1] else { return nil }
            guard let b2 = self[cursor, offset: offset + 2] else { return nil }
            guard let b3 = self[cursor, offset: offset + 3] else { return nil }

            guard b1 & 0xC0 == 0x80 else {
                return nil
            }
            guard b2 & 0xC0 == 0x80 else {
                return nil
            }
            guard b3 & 0xC0 == 0x80 else {
                return nil
            }

            // Reject overlong encodings and code points beyond the Unicode scalar range.
            if (first == 0xF0 && b1 < 0x90) || (first == 0xF4 && b1 >= 0x90) {
                return nil
            }

            let value =
                (UInt32(first & 0x07) << 18)
                | (UInt32(b1 & 0x3F) << 12)
                | (UInt32(b2 & 0x3F) << 6)
                | UInt32(b3 & 0x3F)

            return Unicode.Scalar(value)

        default:
            // Continuation bytes and invalid lead bytes cannot start a scalar.
            return nil
        }
    }
}

extension Source {
    @inlinable
    @inline(always)
    subscript(_ cursor: Cursor, offset offset: Int) -> Byte? {
        self[cursor.incremented(by: offset)]
    }

    /// Whether `cursor` is at a JSON5 token boundary.
    ///
    /// A token may be followed by EOF, a JSON delimiter, JSON5 whitespace, or
    /// a comment. JSON5 treats `//` and `/* ... */` comments as whitespace, so
    /// a comment start also terminates the preceding token.
    @inlinable
    @inline(always)
    func isTokenBoundary(at cursor: Cursor) -> Bool {
        if isEOF(cursor) {
            return true
        }

        guard let scalar = self[scalar: cursor] else {
            return false
        }

        if scalar._isJSONDelimiter || lengthForWhitespace(scalar, at: cursor) ?? 0 > 0 {
            return true
        }

        guard scalar == ._slash else {
            return false
        }

        guard let next = self[scalar: cursor, offset: 1] else {
            return false
        }

        return next == ._slash || next == ._asterisk
    }

    /// The number of bytes occupied by JSON5 whitespace at `cursor`.
    ///
    /// Returns 0 when the bytes at `cursor` are not JSON5 whitespace.
    ///
    /// JSON5 whitespace includes line terminators, NBSP, BOM, and the Unicode
    /// space separator category (Zs).
    @inlinable
    @inline(always)
    func lengthForWhitespace(_ first: Unicode.Scalar? = nil, at cursor: Cursor) -> Int? {
        guard let scalar = first ?? self[scalar: cursor] else { return nil }

        switch scalar {
        case ._space, ._tab, ._verticalTab, ._formFeed, ._newline, ._return:
            return 1

        case ._noBreakSpace,
            ._oghamSpaceMark,
            ._lineSeparator,
            ._paragraphSeparator,
            ._narrowNoBreakSpace,
            ._mediumMathematicalSpace,
            ._ideographicSpace,
            ._zeroWidthNoBreakSpace:
            return scalar.utf8.count

        case ._enQuad ... ._hairSpace:
            // EN QUAD ... HAIR SPACE
            return scalar.utf8.count

        default:
            return 0
        }
    }

    /// The number of bytes occupied by a JSON5 line terminator at `cursor`.
    ///
    /// Returns 0 when the bytes at `cursor` are not a JSON5 line terminator.
    @inlinable
    @inline(always)
    func lengthForLineTerminator(_ first: Unicode.Scalar? = nil, at cursor: Cursor) -> Int? {
        guard let scalar = first ?? self[scalar: cursor] else { return nil }

        switch scalar {
        case ._return:
            if self[scalar: cursor, offset: 1] == ._newline {
                return 2
            }
            return 1

        case ._newline:
            return 1

        // U+2028 LINE SEPARATOR, U+2029 PARAGRAPH SEPARATOR
        case ._lineSeparator, ._paragraphSeparator:
            return scalar.utf8.count

        default:
            return 0
        }
    }
}

extension Unicode.Scalar {
    @usableFromInline
    var _isJSONDelimiter: Bool {
        switch self {
        case ._space, ._return, ._newline, ._tab, ._verticalTab, ._formFeed,
            ._comma, ._colon, ._rightBracket, ._rightBrace:
            return true
        default:
            return false
        }
    }
}
