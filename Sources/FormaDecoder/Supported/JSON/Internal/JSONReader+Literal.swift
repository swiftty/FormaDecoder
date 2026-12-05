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

        do throws(JSONError) {
            guard let scalar = source[scalar: cursor] else {
                throw .brokenJSON(at: source.location(at: cursor))
            }
            switch scalar {
            case ._t:
                cursor.increment(by: scalar.utf8.count)
                try consumeExpectedString("rue", from: start)
                return true

            case ._f:
                cursor.increment(by: scalar.utf8.count)
                try consumeExpectedString("alse", from: start)
                return false

            default:
                break
            }
        } catch {
            cursor = start
            throw error
        }

        throw .invalidType(at: source.location(at: cursor))
    }
}
