extension JSONReader {

    enum IntegerResult<T: FixedWidthInteger>: Equatable {
        case value(T)
        case maybeFloatingPoint(hint: FloatingPointHint?)
        case outOfRange(received: String)

        enum FloatingPointHint: Equatable {
            case infinity(negative: Bool, end: Cursor)
            case nan(negative: Bool, end: Cursor)
        }

        var parseSucceeded: Bool {
            if case .value = self {
                return true
            }
            return false
        }

        fileprivate static func outOfRange(
            hex: Bool,
            hint source: borrowing Source,
            from start: Cursor,
            consumed: Cursor,
        ) throws(JSONError) -> Self {
            var end = consumed
            while let byte = source[end] {
                let isNumber = (UInt8._0 ... ._9).contains(byte) || (hex && byte._hexDigitValue != nil)

                if !isNumber {
                    break
                }
                end.increment()
            }

            if let byte = source[end] {
                if byte == ._dot || byte == ._e || byte == ._E {
                    return .maybeFloatingPoint(hint: nil)
                }
                if !source.isTokenBoundary(at: end) {
                    throw .brokenJSON(at: source.location(at: end))
                }
            }

            return source.extracting(unchecked: start..<end).withTemporaryString { string in
                outOfRange(received: "\(string)")
            }
        }
    }

    mutating func parseInteger<T: FixedWidthInteger>(as type: T.Type) throws(JSONError) -> IntegerResult<T> {
        let start = cursor
        let result: IntegerResult<T>
        do throws(JSONError) {
            guard let byte = source[cursor] else {
                throw .brokenJSON(at: source.location(at: cursor))
            }
            switch byte {
            case ._dot:
                return .maybeFloatingPoint(hint: nil)

            case ._minus:
                cursor.increment()
                result = try _parseInteger(as: type, negative: true, start: start)

            case ._plus:
                cursor.increment()
                fallthrough

            default:
                result = try _parseInteger(as: type, negative: false, start: start)
            }
        } catch {
            cursor = start
            throw error
        }
        if !result.parseSucceeded {
            cursor = start
        }

        return result
    }

    private mutating func _parseInteger<T: FixedWidthInteger>(as type: T.Type, negative: Bool, start: Cursor)
        throws(JSONError) -> IntegerResult<T>
    {
        let firstDigitCursor = cursor
        guard let firstDigit = source[firstDigitCursor] else {
            throw .brokenJSON(at: source.location(at: firstDigitCursor))
        }
        cursor.increment()

        var result: T
        if _fastPath(._1 <= firstDigit && firstDigit <= ._9) {
            result = T(truncatingIfNeeded: firstDigit - ._0)
            if negative {
                let overflow: Bool
                (result, overflow) = T.zero.subtractingReportingOverflow(result)
                if overflow {
                    return try .outOfRange(hex: false, hint: source, from: start, consumed: cursor)
                }
            }
        } else {
            switch firstDigit {
            case ._0:
                if source.isTokenBoundary(at: cursor) {
                    return .value(0)
                }

                guard let byte = source[cursor] else {
                    throw .brokenJSON(at: source.location(at: cursor))
                }

                switch byte {
                case ._x, ._X:
                    cursor.increment()
                    guard source[cursor]?._hexDigitValue != nil else {
                        throw .brokenJSON(at: source.location(at: cursor))
                    }
                    return try _parseHexInteger(as: type, negative: negative, start: start)

                case ._dot, ._e, ._E:
                    return .maybeFloatingPoint(hint: nil)

                case ._0 ... ._9:
                    throw .brokenJSON(at: source.location(at: cursor))

                default:
                    throw .brokenJSON(at: source.location(at: cursor))
                }

            case ._dot, ._e, ._E:
                return .maybeFloatingPoint(hint: nil)

            case ._I:
                try consumeExpectedString("nfinity", from: start)
                return .maybeFloatingPoint(hint: .infinity(negative: negative, end: cursor))

            case ._N:
                try consumeExpectedString("aN", from: start)
                return .maybeFloatingPoint(hint: .nan(negative: negative, end: cursor))

            default:
                throw .invalidType(at: source.location(at: firstDigitCursor))
            }
        }

        let shift: T = 10
        while let digit = source[cursor] {
            let restDigit: T
            if _fastPath((UInt8._0 ... ._9).contains(digit)) {
                cursor.increment()
                restDigit = T(truncatingIfNeeded: digit - ._0)
            } else if digit == ._dot || digit == ._e || digit == ._E {
                return .maybeFloatingPoint(hint: nil)
            } else if source.isTokenBoundary(at: cursor) {
                break
            } else {
                throw .brokenJSON(at: source.location(at: cursor))
            }

            let overflow1: Bool
            (result, overflow1) = result.multipliedReportingOverflow(by: shift)
            let overflow2: Bool
            (result, overflow2) =
                (negative
                    ? result.subtractingReportingOverflow(restDigit)
                    : result.addingReportingOverflow(restDigit))
            guard _fastPath(!overflow1 && !overflow2) else {
                return try .outOfRange(hex: false, hint: source, from: start, consumed: cursor)
            }
        }

        return .value(result)
    }

    private mutating func _parseHexInteger<T: FixedWidthInteger>(as type: T.Type, negative: Bool, start: Cursor)
        throws(JSONError) -> IntegerResult<T>
    {
        var result: T = .zero
        let shift: T = 16

        while let digit = source[cursor] {
            guard let value = digit._hexDigitValue else {
                guard source.isTokenBoundary(at: cursor) else {
                    throw .brokenJSON(at: source.location(at: cursor))
                }
                break
            }
            cursor.increment()
            let restDigit = T(truncatingIfNeeded: value)

            let overflow1: Bool
            (result, overflow1) = result.multipliedReportingOverflow(by: shift)
            let overflow2: Bool
            (result, overflow2) =
                (negative
                    ? result.subtractingReportingOverflow(restDigit)
                    : result.addingReportingOverflow(restDigit))
            guard _fastPath(!overflow1 && !overflow2) else {
                return try .outOfRange(hex: true, hint: source, from: start, consumed: cursor)
            }
        }

        return .value(result)
    }
}

extension JSONReader {
    /// The raw text of the numeric token at the current cursor.
    ///
    /// The cursor is left unchanged. The token ends at EOF or the next JSON
    /// delimiter.
    func numberTokenDescription() -> String {
        var end = cursor
        while !source.isTokenBoundary(at: end) {
            guard let scalar = source[scalar: end] else {
                break
            }
            end.increment(by: scalar.utf8.count)
        }
        return source.extracting(unchecked: cursor..<end).withTemporaryString { "\($0)" }
    }
}
