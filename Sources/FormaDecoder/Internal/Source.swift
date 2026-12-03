public import struct Foundation::Data

public struct Source: ~Escapable {
    public typealias Byte = UInt8

    @usableFromInline
    let bytes: RawSpan

    @usableFromInline
    let isKnownUTF8: Bool

    @_lifetime(borrow string)
    public init(string: borrowing String) {
        self.init(span: string.utf8Span.span.bytes, isKnownUTF8: true)
    }

    @_lifetime(borrow data)
    public init(data: borrowing Data, isKnownUTF8: Bool) {
        self.init(span: data.bytes, isKnownUTF8: isKnownUTF8)
    }

    @usableFromInline
    @_lifetime(copy span)
    init(span: RawSpan, isKnownUTF8: Bool) {
        self.bytes = span
        self.isKnownUTF8 = isKnownUTF8
    }
}

extension Source {
    /// Returns the byte at `cursor` without checking for EOF.
    ///
    /// - Precondition: `!isEOF(cursor)`.
    @inlinable
    @inline(__always)
    public subscript(unchecked cursor: Cursor) -> Byte {
        bytes[cursor.value]
    }

    /// Returns the byte at `cursor`, or `nil` when `cursor` is at EOF.
    @inlinable
    @inline(__always)
    public subscript(_ cursor: Cursor) -> Byte? {
        if _fastPath(!isEOF(cursor)) {
            return self[unchecked: cursor]
        }
        return nil
    }

    /// Maps a cursor range to the byte offsets of this source.
    @inlinable
    @inline(__always)
    func byteRange(for subrange: Range<Cursor>) -> Range<Int> {
        let lowerBound = subrange.lowerBound.value
        let upperBound = subrange.upperBound.value
        return (lowerBound..<upperBound).clamped(to: 0..<bytes.byteCount)
    }

    @inlinable
    @inline(__always)
    public func extracting(unchecked subrange: Range<Cursor>) -> Source {
        Source(span: bytes.extracting(byteRange(for: subrange)), isKnownUTF8: isKnownUTF8)
    }

    @inlinable
    @inline(__always)
    public func extracting(unchecked subrange: ClosedRange<Cursor>) -> Source {
        let lowerBound = subrange.lowerBound.value
        let upperBound = subrange.upperBound.value
        let range = (lowerBound..<(upperBound + 1)).clamped(to: 0..<bytes.byteCount)
        return Source(span: bytes.extracting(range), isKnownUTF8: isKnownUTF8)
    }

    @inlinable
    @inline(__always)
    public func extracting(unchecked subrange: PartialRangeFrom<Cursor>) -> Source {
        let lowerBound = min(max(subrange.lowerBound.value, 0), bytes.byteCount)
        return Source(span: bytes.extracting(lowerBound...), isKnownUTF8: isKnownUTF8)
    }

    @inlinable
    @inline(__always)
    public func starts(with prefix: some Collection<Byte>) -> Bool {
        bytes.withUnsafeBytes { $0.starts(with: prefix) }
    }

    /// Whether `subrange` contains `byte`.
    @inlinable
    @inline(__always)
    package func contains(_ byte: Byte, in subrange: Range<Cursor>) -> Bool {
        for index in byteRange(for: subrange) where bytes[index] == byte {
            return true
        }
        return false
    }

    @inlinable
    @inline(__always)
    public func isEOF(_ cursor: Cursor) -> Bool {
        cursor.value >= bytes.byteCount
    }
}

extension Source {
    /// A human-readable source location.
    ///
    /// `line` and `column` are 1-based. `column` counts extended grapheme
    /// clusters (Swift's `Character`), not bytes or UTF-16 code units.
    public struct Location: Equatable, Hashable, Sendable {
        public var line: Int
        public var column: Int
    }

    /// Returns the location of the position after consuming `cursor` bytes.
    ///
    /// The position before the first byte is `line: 1, column: 1`. The end of
    /// the source points one character past its last character.
    public func location(at cursor: Cursor) -> Location {
        var end = min(max(cursor.value, 0), bytes.byteCount)

        // A cursor can point into the middle of a multi-byte UTF-8 scalar.
        // Back up to the scalar boundary so the prefix decodes without
        // introducing a replacement character.
        while end > 0, end < bytes.byteCount {
            let byte = bytes[end]
            guard byte & 0b1100_0000 == 0b1000_0000 else { break }
            end -= 1
        }

        let prefix = bytes.extracting(0..<end)
        let string = prefix.withUnsafeBytes { String(decoding: $0, as: UTF8.self) }
        var line = 1
        var column = 1

        for character in string {
            switch character {
            case "\r", "\n", "\r\n":
                line += 1
                column = 1
            default:
                column += 1
            }
        }

        return Location(line: line, column: column)
    }
}
