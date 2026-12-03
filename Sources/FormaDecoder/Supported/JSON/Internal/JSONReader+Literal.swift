extension JSONReader {

    mutating func parseNull() throws(JSONError) {
        let start = cursor

        do throws(JSONError) {
            guard source[scalar: cursor] == ._n else {
                throw .invalidType(at: source.location(at: cursor))
            }
            cursor.increment()
            try consumeExpectedString("ull", from: start)
            return
        } catch {
            cursor = start
            throw error
        }
    }

    mutating func parseBool() throws(JSONError) -> Bool {
        let start = cursor

        let pattern: [Unicode.Scalar: (StaticString, Bool)] = [
            ._t: ("rue", true),
            ._f: ("alse", false),
        ]

        do throws(JSONError) {
            guard let scalar = source[scalar: cursor] else {
                throw .brokenJSON(at: source.location(at: cursor))
            }
            if let (rest, result) = pattern[scalar] {
                cursor.increment(by: scalar.utf8.count)
                try consumeExpectedString(rest, from: start)
                return result
            }
        } catch {
            cursor = start
            throw error
        }

        throw .invalidType(at: source.location(at: cursor))
    }
}
