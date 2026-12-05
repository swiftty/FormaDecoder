public import struct Foundation::CGFloat
public import struct Foundation::Data
public import struct Foundation::Date

public protocol Decodable: ~Copyable {
    associatedtype DecodingContext: ~Copyable & ~Escapable = Void

    init(from decoder: inout some Decoder & ~Escapable, context: inout DecodingContext) throws(DecodingError)
}

// MARK: -

public protocol Decoder: ~Escapable {
    var codingPath: CodingPath { borrow }

    @_lifetime(self: copy self)
    mutating func decode<T>(
        _ type: T.Type,
        with context: inout T.DecodingContext,
    ) throws(DecodingError) -> T
    where T: Decodable & ~Copyable

    @_lifetime(self: copy self)
    mutating func decode<Element>(
        _ type: [Element].Type,
        with context: inout Element.DecodingContext,
    ) throws(DecodingError) -> [Element]
    where Element: Decodable

    @_lifetime(self: copy self)
    mutating func decode<let size: Int, Element>(
        _ type: InlineArray<size, Element>.Type,
        with context: inout Element.DecodingContext,
    ) throws(DecodingError) -> InlineArray<size, Element>
    where Element: Decodable

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: [Key: Value].Type,
        with context: inout Value.DecodingContext,
    ) throws(DecodingError) -> [Key: Value]
    where Key: CodingKeyRepresentable, Value: Decodable

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: KeyValuePairs<Key, Value>.Type,
        with context: inout Value.DecodingContext,
    ) throws(DecodingError) -> KeyValuePairs<Key, Value>
    where Key: CodingKeyRepresentable, Value: Decodable

    // where DecodingContext == Void
    @_lifetime(self: copy self)
    mutating func decode<T>(
        _ type: T.Type
    ) throws(DecodingError) -> T
    where T: Decodable & ~Copyable, T.DecodingContext == Void

    @_lifetime(self: copy self)
    mutating func decode<Element>(
        _ type: [Element].Type
    ) throws(DecodingError) -> [Element]
    where Element: Decodable, Element.DecodingContext == Void

    @_lifetime(self: copy self)
    mutating func decode<let size: Int, Element>(
        _ type: InlineArray<size, Element>.Type
    ) throws(DecodingError) -> InlineArray<size, Element>
    where Element: Decodable, Element.DecodingContext == Void

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: [Key: Value].Type
    ) throws(DecodingError) -> [Key: Value]
    where Key: CodingKeyRepresentable, Value: Decodable, Value.DecodingContext == Void

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: KeyValuePairs<Key, Value>.Type
    ) throws(DecodingError) -> KeyValuePairs<Key, Value>
    where Key: CodingKeyRepresentable, Value: Decodable, Value.DecodingContext == Void

    ///
    @_lifetime(self: copy self)
    mutating func decode(_ type: Bool.Type) throws(DecodingError) -> Bool

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int.Type) throws(DecodingError) -> Int

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int8.Type) throws(DecodingError) -> Int8

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int16.Type) throws(DecodingError) -> Int16

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int32.Type) throws(DecodingError) -> Int32

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int64.Type) throws(DecodingError) -> Int64

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int128.Type) throws(DecodingError) -> Int128

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt.Type) throws(DecodingError) -> UInt

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt8.Type) throws(DecodingError) -> UInt8

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt16.Type) throws(DecodingError) -> UInt16

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt32.Type) throws(DecodingError) -> UInt32

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt64.Type) throws(DecodingError) -> UInt64

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt128.Type) throws(DecodingError) -> UInt128

    @_lifetime(self: copy self)
    mutating func decode(_ type: Float.Type) throws(DecodingError) -> Float

    @_lifetime(self: copy self)
    mutating func decode(_ type: Double.Type) throws(DecodingError) -> Double

    @_lifetime(self: copy self)
    mutating func decode(_ type: CGFloat.Type) throws(DecodingError) -> CGFloat

    @_lifetime(self: copy self)
    mutating func decode(_ type: Float16.Type) throws(DecodingError) -> Float16

    @_lifetime(self: copy self)
    mutating func decode(_ type: String.Type) throws(DecodingError) -> String

    @_lifetime(self: copy self)
    mutating func decode(_ type: Date.Type) throws(DecodingError) -> Date

    @_lifetime(self: copy self)
    mutating func decode(_ type: Data.Type) throws(DecodingError) -> Data

    @_lifetime(self: copy self)
    mutating func decodeNil() throws(DecodingError) -> Bool

    @_lifetime(self: copy self)
    mutating func decode<Key: CodingKey, T: ~Copyable>(
        keyedBy type: Key.Type,
        body: (inout AnyKeyedDecodingContainer<Key>) throws(DecodingError) -> T,
    ) throws(DecodingError) -> T

    @_lifetime(self: copy self)
    mutating func decode<T: ~Copyable>(
        body: (inout AnyUnkeyedDecodingContainer) throws(DecodingError) -> T
    ) throws(DecodingError) -> T
}

// MARK: - context-free decoding

public extension Decoder where Self: ~Escapable {
    @_lifetime(self: copy self)
    mutating func decode<T>(
        _ type: T.Type
    ) throws(DecodingError) -> T
    where T: Decodable & ~Copyable, T.DecodingContext == Void {
        var context: Void = ()
        return try decode(type, with: &context)
    }

    @_lifetime(self: copy self)
    mutating func decode<Element>(
        _ type: [Element].Type
    ) throws(DecodingError) -> [Element]
    where Element: Decodable, Element.DecodingContext == Void {
        var context: Void = ()
        return try decode(type, with: &context)
    }

    @_lifetime(self: copy self)
    mutating func decode<let size: Int, Element>(
        _ type: InlineArray<size, Element>.Type
    ) throws(DecodingError) -> InlineArray<size, Element>
    where Element: Decodable, Element.DecodingContext == Void {
        var context: Void = ()
        return try decode(type, with: &context)
    }

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: [Key: Value].Type
    ) throws(DecodingError) -> [Key: Value]
    where Key: CodingKeyRepresentable, Value: Decodable, Value.DecodingContext == Void {
        var context: Void = ()
        return try decode(type, with: &context)
    }

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: KeyValuePairs<Key, Value>.Type
    ) throws(DecodingError) -> KeyValuePairs<Key, Value>
    where Key: CodingKeyRepresentable, Value: Decodable, Value.DecodingContext == Void {
        var context: Void = ()
        return try decode(type, with: &context)
    }
}

// MARK: - JSONKeyedDecodingContainer

public protocol JSONKeyedDecodingContainer<Key>: ~Copyable, ~Escapable {
    associatedtype Key: CodingKey
}

// MARK: - JSONUnkeyedDecodingContainer

public protocol JSONUnkeyedDecodingContainer: ~Copyable, ~Escapable {

}

// MARK: - primitive types
extension Bool: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Self.self)
    }
}

extension String: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Self.self)
    }
}

// MARK: integer types

extension Int: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Self.self)
    }
}

extension Int8: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Int8.self)
    }
}

extension Int16: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Int16.self)
    }
}

extension Int32: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Int32.self)
    }
}

extension Int64: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Int64.self)
    }
}

extension Int128: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Int128.self)
    }
}

extension UInt: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt.self)
    }
}

extension UInt8: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt8.self)
    }
}

extension UInt16: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt16.self)
    }
}

extension UInt32: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt32.self)
    }
}

extension UInt64: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt64.self)
    }
}

extension UInt128: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt128.self)
    }
}

// MARK: floating point types

extension Float: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Float.self)
    }
}

extension Double: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Double.self)
    }
}

extension CGFloat: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(CGFloat.self)
    }
}

extension Float16: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Float16.self)
    }
}

// MARK: optional

extension Optional: Decodable where Wrapped: Decodable {
    public typealias DecodingContext = Wrapped.DecodingContext

    @inline(always)
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout Wrapped.DecodingContext,
    ) throws(DecodingError) {
        if try decoder.decodeNil() {
            self = .none
        } else {
            self = .some(try decoder.decode(Wrapped.self, with: &context))
        }
    }
}

// MARK: array

extension Array: Decodable where Element: Decodable {
    public typealias DecodingContext = Element.DecodingContext

    @inline(always)
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout DecodingContext,
    ) throws(DecodingError) {
        self = try decoder.decode(Self.self, with: &context)
    }
}

extension InlineArray: Decodable where Element: Decodable {
    public typealias DecodingContext = Element.DecodingContext

    @inline(always)
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout DecodingContext,
    ) throws(DecodingError) {
        self = try decoder.decode(Self.self, with: &context)
    }
}

// MARK: dictionary

extension Dictionary: Decodable where Key: CodingKeyRepresentable, Value: Decodable {
    public typealias DecodingContext = Value.DecodingContext

    @inline(always)
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout DecodingContext,
    ) throws(DecodingError) {
        self = try decoder.decode(Self.self, with: &context)
    }
}

extension KeyValuePairs: Decodable where Key: CodingKeyRepresentable, Value: Decodable {
    public typealias DecodingContext = Value.DecodingContext

    @inline(always)
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout DecodingContext,
    ) throws(DecodingError) {
        self = try decoder.decode(Self.self, with: &context)
    }
}

// MARK: raw representable

extension RawRepresentable where Self: Decodable, RawValue: Decodable {
    public typealias DecodingContext = RawValue.DecodingContext

    @inline(always)
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout RawValue.DecodingContext,
    ) throws(DecodingError) {
        let rawValue = try decoder.decode(RawValue.self, with: &context)
        guard let result = Self.init(rawValue: rawValue) else {
            throw .dataCorrupted(debugDescription: "Invalid raw value \(rawValue) for tyoe \(Self.self)")
        }

        self = result
    }
}

// MARK: date

extension Date: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Self.self)
    }
}

// MARK: data

extension Data: Decodable {
    @inline(always)
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Self.self)
    }
}
