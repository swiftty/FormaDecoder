extension JSONReader {
    /// Consumes one JSON value without producing it.
    ///
    /// This is used by keyed containers to walk over values that have not been
    /// requested yet. The value may be any JSON5 value, including nested
    /// objects and arrays.
    mutating func skipValue() throws(JSONError) {
        let ch = try consumeWhitespaceAndPeek()
        switch ch {
        case ._leftBrace:
            try skipObject()

        case ._leftBracket:
            try skipArray()

        case ._doubleQuote, ._singleQuote:
            try skipString(quote: ch)

        default:
            try skipScalar()
        }
    }

    private mutating func skipObject() throws(JSONError) {
        try parseDictionaryBeginning()

        var isInitial = true
        while try expectDictionaryInfix(initial: isInitial) {
            if let ch = source[scalar: cursor], ch == ._doubleQuote || ch == ._singleQuote {
                try skipString(quote: ch)
            } else {
                try skipIdentifier()
            }
            try expectDictionaryKeySeparator()
            try skipValue()
            isInitial = false
        }
    }

    private mutating func skipArray() throws(JSONError) {
        try parseArrayBeginning()

        var isInitial = true
        while try expectArrayInfix(initial: isInitial) {
            try skipValue()
            isInitial = false
        }
    }

    private mutating func skipString(quote: Unicode.Scalar) throws(JSONError) {
        cursor.increment(by: quote.utf8.count)

        while let ch = source[scalar: cursor] {
            if ch == quote {
                cursor.increment(by: ch.utf8.count)
                return
            }

            if ch == ._backSlash {
                cursor.increment()
                guard let escaped = source[scalar: cursor] else {
                    return
                }
                cursor.increment(by: escaped.utf8.count)
            } else {
                cursor.increment(by: ch.utf8.count)
            }
        }
    }

    private mutating func skipIdentifier() throws(JSONError) {
        _ = try parseIdentifier()
    }

    private mutating func skipScalar() throws(JSONError) {
        let start = cursor

        while !source.isTokenBoundary(at: cursor) {
            guard let scalar = source[scalar: cursor] else {
                throw .brokenJSON(at: source.location(at: cursor))
            }
            cursor.increment(by: scalar.utf8.count)
        }

        guard cursor > start else {
            throw .brokenJSON(at: source.location(at: start))
        }
    }
}
