import Foundation

private extension String {
    var isExplicitInfinityLiteral: Bool {
        switch self {
        case "Infinity", "+Infinity", "-Infinity":
            return true
        default:
            return false
        }
    }
}

private extension BinaryFloatingPoint {
    static func from(_ string: String) -> Self? {
        let string =
            string.hasPrefix("0X") || string.dropFirst().hasPrefix("0X")  // -0X..., +0X...
            ? string.replacingOccurrences(of: "0X", with: "0x")
            : string

        switch self {
        case let type as Float.Type:
            guard let raw = type.init(string) else {
                return nil
            }
            return self.init(raw)

        case let type as Double.Type:
            guard let raw = type.init(string) else {
                return nil
            }
            return self.init(raw)

        case is CGFloat.Type:
            guard let raw = CGFloat.NativeType(string) else {
                return nil
            }
            return self.init(raw)

        default:
            guard let raw = Double(string) else {
                return nil
            }
            return self.init(raw)
        }
    }
}

extension JSONReader {

    enum FloatingPointResult<T: BinaryFloatingPoint>: Equatable {
        case value(T)
        /// The finite literal did not fit in `T`.
        ///
        /// `received` contains the whole numeric token, from its first
        /// character up to EOF or the next JSON delimiter.
        case outOfRange(received: String)

        var parseSucceeded: Bool {
            if case .value = self {
                return true
            }
            return false
        }
    }

    mutating func parseFloatingPoint<T: BinaryFloatingPoint>(as type: T.Type) throws(JSONError) -> FloatingPointResult<
        T
    > {
        let start = cursor
        var scan = cursor

        // An optional leading sign applies to every JSON5 numeric form.
        if let byte = source[scan], byte == ._plus || byte == ._minus {
            scan.increment()
        }

        if matchesASCII("Infinity", at: scan) {
            scan.increment(by: 8)
            try requireTokenBoundary(at: scan)
            return try finish(type, from: start, to: scan)
        }

        if matchesASCII("NaN", at: scan) {
            scan.increment(by: 3)
            try requireTokenBoundary(at: scan)
            return try finish(type, from: start, to: scan)
        }

        // Hexadecimal integer literal.
        if source[scan] == ._0,
            let marker = source[scan, offset: 1],
            marker == ._x || marker == ._X
        {
            scan.increment(by: 2)
            guard source[scan]?._hexDigitValue != nil else {
                throw .invalidType(at: source.location(at: scan))
            }
            while source[scan]?._hexDigitValue != nil {
                scan.increment()
            }
            try requireTokenBoundary(at: scan)
            return try finish(type, from: start, to: scan)
        }

        // Decimal literal.
        if source[scan] == ._dot {
            // `.5` has no integer part, but requires at least one fraction digit.
            scan.increment()
            guard isDecimalDigit(source[scan]) else {
                throw .invalidType(at: source.location(at: scan))
            }
            repeat { scan.increment() } while isDecimalDigit(source[scan])
        } else {
            if source[scan] == ._0 {
                // A leading zero cannot be followed by more integer digits.
                scan.increment()
            } else if let byte = source[scan], ._1 <= byte, byte <= ._9 {
                scan.increment()
                while let byte = source[scan], ._0 <= byte, byte <= ._9 {
                    scan.increment()
                }
            } else {
                throw .invalidType(at: source.location(at: scan))
            }

            if source[scan] == ._dot {
                scan.increment()
                while isDecimalDigit(source[scan]) {
                    scan.increment()
                }
            }
        }

        // An exponent is only consumed when it is complete, so an incomplete
        // exponent leaves the failure at the end of the mantissa.
        if source[scan] == ._e || source[scan] == ._E {
            var probe = scan.incremented()
            if let byte = source[probe], byte == ._plus || byte == ._minus {
                probe.increment()
            }
            if isDecimalDigit(source[probe]) {
                probe.increment()
                while isDecimalDigit(source[probe]) {
                    probe.increment()
                }
                scan = probe
            }
        }

        try requireTokenBoundary(at: scan)
        return try finish(type, from: start, to: scan)
    }

    /// Parses the numeric token in `start..<end` and advances the cursor on success.
    ///
    /// On `.outOfRange` the cursor is left at `start`, matching the other
    /// numeric parsers.
    private mutating func finish<T: BinaryFloatingPoint>(
        _ type: T.Type,
        from start: Cursor,
        to end: Cursor,
    ) throws(JSONError) -> FloatingPointResult<T> {
        let parsed = try result(for: type, from: start, to: end)
        if parsed.parseSucceeded {
            cursor = end
        }
        return parsed
    }

    private func result<T: BinaryFloatingPoint>(
        for _: T.Type,
        from start: Cursor,
        to end: Cursor,
    ) throws(JSONError) -> FloatingPointResult<T> {
        try source.extracting(unchecked: start..<end).withTemporaryString {
            str throws(JSONError) -> FloatingPointResult<T> in
            guard let number = T.from(str) else {
                // Invalid numeric strings tend to have the problem toward the
                // rear of the consumed text, so report the last consumed
                // character rather than the start of the literal.
                throw .brokenJSON(at: source.location(at: end.incremented(by: -1)))
            }
            if number.isInfinite, !str.isExplicitInfinityLiteral {
                // A finite literal that does not fit in `T` is out of range.
                // Explicit "Infinity" literals are valid and must not be rejected.
                return .outOfRange(received: str)
            }
            return .value(number)
        }
    }

    private func requireTokenBoundary(at cursor: Cursor) throws(JSONError) {
        guard source.isTokenBoundary(at: cursor) else {
            throw .invalidType(at: source.location(at: cursor))
        }
    }

    private func matchesASCII(_ literal: StaticString, at cursor: Cursor) -> Bool {
        var position = cursor
        var matches = true
        literal.withUTF8Buffer { buffer in
            for byte in buffer {
                guard let actual = source[position], actual == byte else {
                    matches = false
                    return
                }
                position.increment()
            }
        }
        return matches
    }

    @inline(__always)
    private func isDecimalDigit(_ byte: UInt8?) -> Bool {
        guard let byte else { return false }
        return UInt8._0 <= byte && byte <= UInt8._9
    }
}
