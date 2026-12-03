extension JSONReader {
    mutating func parseDictionaryBeginning() throws(JSONError) {
        guard let ch = source[scalar: cursor] else {
            throw .unexpectedEndOfFile
        }
        guard ch == ._leftBrace else {
            throw .unexpectedCharacter(at: source.location(at: cursor))
        }
        cursor.increment()
    }

    mutating func expectDictionaryInfix(initial: Bool) throws(JSONError) -> Bool {
        let ch = try consumeWhitespaceAndPeek()
        switch (initial, ch) {
        case (_, ._rightBrace):
            cursor.increment()
            return false

        case (false, ._comma):
            cursor.increment()
            // e.g. `{"a": 1,}`
            if try consumeWhitespaceAndPeek() == ._rightBrace {
                cursor.increment()
                return false
            }
            return true

        case (true, _):
            return true

        case (false, _):
            throw .unexpectedCharacter(at: source.location(at: cursor))
        }
    }

    mutating func expectDictionaryKeySeparator() throws(JSONError) {
        let ch = try consumeWhitespaceAndPeek()
        guard ch == ._colon else {
            throw .unexpectedCharacter(at: source.location(at: cursor))
        }
        cursor.increment()
    }
}
