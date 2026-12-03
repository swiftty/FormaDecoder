public struct Cursor: Sendable, Hashable {
    @usableFromInline
    var value: Int

    @usableFromInline
    init(value: Int) {
        self.value = value
    }
}

extension Cursor: Comparable {
    public static func < (lhs: Cursor, rhs: Cursor) -> Bool {
        lhs.value < rhs.value
    }
}

public extension Cursor {
    static var zero: Cursor { .init(value: 0) }

    @inlinable
    @inline(always)
    mutating func increment(by offset: Int = 1) {
        value += offset
    }

    @inlinable
    @inline(always)
    func incremented(by offset: Int = 1) -> Self {
        Cursor(value: value + offset)
    }
}

public extension Cursor {

    @inlinable
    @inline(always)
    func distance(to other: Cursor) -> Int {
        value - other.value
    }
}
