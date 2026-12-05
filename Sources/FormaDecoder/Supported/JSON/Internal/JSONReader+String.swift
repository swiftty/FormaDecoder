private extension Source {
    func appendBytes(in subrange: Range<Cursor>, to buffer: inout [UInt8]) {
        extracting(unchecked: subrange).withUnsafeBytes {
            buffer.append(contentsOf: $0)
        }
    }
}

extension Range<Cursor> {
    @inlinable
    @inline(always)
    var byteCount: Int { upperBound.distance(to: lowerBound) }
}

extension JSONReader {
    enum StringResult {
        case range(Range<Cursor>, hasEscapes: Bool)
        case ranges(RangeSet<Cursor>)
    }

    mutating func parseString() throws(JSONError) -> StringResult {
        let start = cursor
        do throws(JSONError) {
            guard let ch = source[scalar: cursor] else {
                throw .brokenJSON(at: source.location(at: cursor))
            }

            switch ch {
            case ._doubleQuote, ._singleQuote:
                return try parseString(quote: ch)

            default:
                throw .invalidType(at: source.location(at: cursor))
            }
        } catch {
            cursor = start
            throw error
        }
    }

    private mutating func parseString(quote: Unicode.Scalar) throws(JSONError) -> StringResult {
        let start = cursor
        cursor.increment(by: quote.utf8.count)
        return try _parseString(quoteSign: quote, start: start)
    }
}

extension JSONReader {

    mutating func parseIdentifier() throws(JSONError) -> StringResult {
        let start = cursor
        do throws(JSONError) {
            var hasEscapes: Bool
            do {
                guard let ch = source[scalar: cursor] else {
                    throw .brokenJSON(at: source.location(at: cursor))
                }
                hasEscapes = ch == ._backSlash
                guard try _consumeIdentifierStart(ch) else {
                    throw .brokenJSON(at: source.location(at: cursor))
                }
            }

            while let ch = source[scalar: cursor] {
                if ch == ._backSlash {
                    hasEscapes = true
                }
                guard try _consumeIdentifierPart(ch) else {
                    break
                }
            }

            if !source.isTokenBoundary(at: cursor) {
                throw .brokenJSON(at: source.location(at: cursor))
            }

            return .range(start..<cursor, hasEscapes: hasEscapes)

        } catch {
            cursor = start
            throw error
        }
    }

    private mutating func _consumeIdentifierStart(_ ch: Unicode.Scalar, initial: Bool = true) throws(JSONError) -> Bool
    {
        if ch == ._dollar {
            cursor.increment(by: ch.utf8.count)
            return true
        }
        if ch == ._underscore {
            cursor.increment(by: ch.utf8.count)
            return true
        }
        if ch == ._backSlash, source[scalar: cursor, offset: 1] == ._u {
            cursor.increment(by: ch.utf8.count + 1)
            guard let value = Unicode.Scalar(try _readHexValue(at: cursor, count: 4)) else {
                throw .brokenJSON(at: source.location(at: cursor))
            }
            if _fastPath(!initial) {
                let tmp = cursor
                guard try _consumeIdentifierPart(value) else {
                    return false
                }
                cursor = tmp.incremented(by: 4)
            } else {
                let tmp = cursor
                guard try _consumeIdentifierStart(value) else {
                    return false
                }
                cursor = tmp.incremented(by: 4)
            }
            return true
        }

        switch ch.properties.generalCategory {
        case .uppercaseLetter,
            .lowercaseLetter,
            .titlecaseLetter,
            .modifierLetter,
            .otherLetter,
            .letterNumber:
            cursor.increment(by: ch.utf8.count)
            return true

        default:
            return false
        }
    }

    private mutating func _consumeIdentifierPart(_ ch: Unicode.Scalar) throws(JSONError) -> Bool {
        if try _consumeIdentifierStart(ch, initial: false) {
            return true
        }
        if ch == ._zeroWidthJoiner || ch == ._zeroWidthNonJoiner {
            cursor.increment(by: ch.utf8.count)
            return true
        }

        switch ch.properties.generalCategory {
        case .nonspacingMark,
            .spacingMark,
            .decimalNumber,
            .connectorPunctuation:
            cursor.increment(by: ch.utf8.count)
            return true

        default:
            return false
        }
    }
}

extension JSONReader {
    private mutating func _parseString(quoteSign: Unicode.Scalar, start: Cursor) throws(JSONError) -> StringResult {
        // Strings without line continuations stay a single range. Only
        // allocate the piece list once a continuation actually splits it.
        var ranges: [Range<Cursor>]?
        var hasEscapes = false
        var open = cursor

        while let scalar = source[scalar: cursor] {
            if scalar == quoteSign {
                let content = open..<cursor
                cursor.increment(by: scalar.utf8.count)

                if !source.isTokenBoundary(at: cursor) {
                    throw .brokenJSON(at: source.location(at: cursor))
                }

                if var ranges {
                    ranges.append(content)
                    return .ranges(.init(ranges))
                }
                return .range(content, hasEscapes: hasEscapes)
            }

            if scalar == ._backSlash {
                hasEscapes = true
                let escapeStart = cursor
                cursor.increment(by: scalar.utf8.count)

                guard let escaped = source[scalar: cursor] else {
                    throw .brokenJSON(at: source.location(at: start))
                }

                let continuationLength = source.lengthForLineTerminator(escaped, at: cursor) ?? 0
                if continuationLength > 0 {
                    cursor.increment(by: continuationLength)
                    if ranges == nil {
                        ranges = []
                    }
                    ranges?.append(open..<escapeStart)
                    open = cursor
                } else {
                    try _consumeEscapeSequence(escaped)
                }
                continue
            }

            // A line feed or carriage return must be escaped in a string.
            // JSON5 additionally allows unescaped U+2028 and U+2029.
            if scalar == ._newline || scalar == ._return {
                throw .brokenJSON(at: source.location(at: cursor))
            }

            cursor.increment(by: scalar.utf8.count)
        }

        throw .brokenJSON(at: source.location(at: start))
    }

    /// Consumes an escape sequence after a reverse solidus.
    ///
    /// The cursor must point at the character following the reverse solidus.
    /// The escape sequence is left in the source; this method only validates
    /// it and advances the cursor past it.
    private mutating func _consumeEscapeSequence(_ escaped: Unicode.Scalar) throws(JSONError) {
        switch escaped {
        case ._x:
            cursor.increment(by: escaped.utf8.count)
            try _consumeHexEscape(digitCount: 2)

        case ._u:
            cursor.increment(by: escaped.utf8.count)
            try _consumeHexEscape(digitCount: 4)

        case ._0:
            // A decimal digit must not follow a reverse solidus followed by a zero.
            let next = cursor.incremented()
            if let nextScalar = source[scalar: next], Unicode.Scalar._asciiNumbers.contains(nextScalar) {
                throw .brokenJSON(at: source.location(at: next))
            }
            cursor.increment(by: escaped.utf8.count)

        case ._1 ... ._9:
            throw .brokenJSON(at: source.location(at: cursor))

        default:
            // Any other character may be escaped.
            cursor.increment(by: escaped.utf8.count)
        }
    }

    /// Consumes `\x` or `\u` followed by the given number of hexadecimal digits.
    ///
    /// The cursor must point at the `x` or `u`.
    private mutating func _consumeHexEscape(digitCount: Int) throws(JSONError) {
        for offset in 0..<digitCount {
            let target = cursor.incremented(by: offset)
            guard source[target]?._hexDigitValue != nil else {
                throw .brokenJSON(at: source.location(at: target))
            }
        }
        cursor.increment(by: digitCount)
    }
}

extension JSONReader {

    mutating func parseStringOrIdentifierValue() throws(JSONError) -> String {
        guard let ch = source[scalar: cursor] else {
            throw .brokenJSON(at: source.location(at: cursor))
        }

        switch ch {
        case ._doubleQuote, ._singleQuote:
            return try parseStringValue(quote: ch)

        default:
            return try parseIdentifierValue()
        }
    }

    /// Parses a string token and returns its unescaped value.
    mutating func parseStringValue() throws(JSONError) -> String {
        try _decodedValue(of: try parseString())
    }

    /// Parses a string token and returns its unescaped value.
    mutating func parseStringValue(quote: Unicode.Scalar) throws(JSONError) -> String {
        try _decodedValue(of: try parseString(quote: quote))
    }

    /// Parses an identifier token and returns its unescaped value.
    mutating func parseIdentifierValue() throws(JSONError) -> String {
        try _decodedValue(of: try parseIdentifier())
    }

    /// Returns the unescaped contents of a string-like token.
    private func _decodedValue(of result: StringResult) throws(JSONError) -> String {
        switch result {
        case .range(let range, let hasEscapes):
            // Strings without escapes are already in their decoded form.
            if !hasEscapes {
                return source.withTemporaryString(in: range) { $0 }
            }
            var bytes: [UInt8] = []
            bytes.reserveCapacity(range.byteCount)
            try _appendDecodedBytes(in: range, to: &bytes)
            return String(decoding: bytes, as: UTF8.self)

        case .ranges(let ranges):
            var bytes: [UInt8] = []
            bytes.reserveCapacity(
                ranges.ranges.reduce(0) { $0 + $1.byteCount }
            )
            for range in ranges.ranges {
                try _appendDecodedBytes(in: range, to: &bytes)
            }
            return String(decoding: bytes, as: UTF8.self)
        }
    }

    /// Appends the unescaped contents of `range` to `bytes`.
    private func _appendDecodedBytes(
        in range: Range<Cursor>,
        to bytes: inout [UInt8],
    ) throws(JSONError) {
        var cursor = range.lowerBound
        var runStart = cursor

        while cursor < range.upperBound {
            guard let byte = source[cursor] else {
                throw .brokenJSON(at: source.location(at: cursor))
            }

            if byte != ._backSlash {
                // Scan raw bytes: continuation bytes never equal the ASCII
                // reverse solidus, so this is safe for multi-byte scalars.
                cursor.increment()
                continue
            }

            if runStart < cursor {
                source.appendBytes(in: runStart..<cursor, to: &bytes)
            }

            cursor.increment()
            guard cursor < range.upperBound, let escaped = source[scalar: cursor] else {
                throw .brokenJSON(at: source.location(at: cursor))
            }

            try _appendEscapeSequence(escaped, from: &cursor, in: range, to: &bytes)
            runStart = cursor
        }

        if runStart < cursor {
            source.appendBytes(in: runStart..<cursor, to: &bytes)
        }
    }

    /// Appends the unescaped form of an escape sequence to `bytes`.
    ///
    /// `cursor` points at the escaped character. It is advanced past the whole
    /// escape sequence.
    private func _appendEscapeSequence(
        _ escaped: Unicode.Scalar,
        from cursor: inout Cursor,
        in range: Range<Cursor>,
        to bytes: inout [UInt8],
    ) throws(JSONError) {
        switch escaped {
        case ._doubleQuote:
            bytes.append(._doubleQuote)
            cursor.increment(by: escaped.utf8.count)

        case ._singleQuote:
            bytes.append(._singleQuote)
            cursor.increment(by: escaped.utf8.count)

        case ._backSlash:
            bytes.append(._backSlash)
            cursor.increment(by: escaped.utf8.count)

        case ._slash:
            bytes.append(._slash)
            cursor.increment(by: escaped.utf8.count)

        case ._b:
            bytes.append(0x08)
            cursor.increment(by: escaped.utf8.count)

        case ._f:
            bytes.append(0x0C)
            cursor.increment(by: escaped.utf8.count)

        case ._n:
            bytes.append(._newline)
            cursor.increment(by: escaped.utf8.count)

        case ._r:
            bytes.append(._return)
            cursor.increment(by: escaped.utf8.count)

        case ._t:
            bytes.append(._tab)
            cursor.increment(by: escaped.utf8.count)

        case ._v:
            bytes.append(._verticalTab)
            cursor.increment(by: escaped.utf8.count)

        case ._0:
            bytes.append(0x00)
            cursor.increment(by: escaped.utf8.count)

        case ._x:
            cursor.increment(by: escaped.utf8.count)
            let scalarValue = try _readHexValue(at: cursor, count: 2)
            _appendUnicodeScalar(scalarValue, to: &bytes)
            cursor.increment(by: 2)

        case ._u:
            cursor.increment(by: escaped.utf8.count)
            let codeUnitValue = try _readHexValue(at: cursor, count: 4)
            cursor.increment(by: 4)

            if 0xD800...0xDBFF ~= codeUnitValue {
                if cursor < range.upperBound,
                    source[scalar: cursor] == ._backSlash,
                    source[scalar: cursor, offset: 1] == ._u
                {
                    let lowCursor = cursor.incremented(by: 2)
                    let lowValue = try _readHexValue(at: lowCursor, count: 4)
                    if 0xDC00...0xDFFF ~= lowValue {
                        let scalarValue =
                            0x10000
                            + ((codeUnitValue - 0xD800) << 10)
                            + (lowValue - 0xDC00)
                        _appendUnicodeScalar(scalarValue, to: &bytes)
                        cursor = lowCursor.incremented(by: 4)
                        return
                    }
                }

                _appendReplacementCharacter(to: &bytes)
            } else if (0xDC00 as UInt32)...0xDFFF ~= codeUnitValue {
                _appendReplacementCharacter(to: &bytes)
            } else {
                _appendUnicodeScalar(codeUnitValue, to: &bytes)
            }

        default:
            // JSON5 allows any character to be escaped.
            _appendScalar(escaped, from: &cursor, to: &bytes)
        }
    }

    /// Reads `count` hexadecimal digits starting at `cursor`.
    private func _readHexValue(at cursor: Cursor, count: Int) throws(JSONError) -> UInt32 {
        var value: UInt32 = 0

        for offset in 0..<count {
            let digitCursor = cursor.incremented(by: offset)
            guard let digit = source[digitCursor]?._hexDigitValue else {
                throw .brokenJSON(at: source.location(at: digitCursor))
            }
            value = (value << 4) | UInt32(digit)
        }

        return value
    }

    /// Appends the UTF-8 encoding of a Unicode scalar to `bytes`.
    private func _appendUnicodeScalar(_ value: UInt32, to bytes: inout [UInt8]) {
        guard let scalar = Unicode.Scalar(value) else {
            _appendReplacementCharacter(to: &bytes)
            return
        }
        bytes.append(contentsOf: scalar.utf8)
    }

    private func _appendReplacementCharacter(to bytes: inout [UInt8]) {
        bytes.append(contentsOf: Unicode.Scalar(0xFFFD)!.utf8)
    }

    /// Appends the UTF-8 bytes of the escaped character to `bytes`.
    private func _appendScalar(
        _ scalar: Unicode.Scalar,
        from cursor: inout Cursor,
        to bytes: inout [UInt8],
    ) {
        bytes.append(contentsOf: scalar.utf8)
        cursor.increment(by: scalar.utf8.count)
    }
}
