import Foundation

public struct ContainerValueDecoder<Out: ~Copyable, Context: ~Copyable & ~Escapable> {
    @usableFromInline
    let _decode: (inout any Decoder & ~Escapable, inout Context) throws(DecodingError) -> Out

    @usableFromInline
    init(_decode: @escaping (inout any Decoder & ~Escapable, inout Context) throws(DecodingError) -> Out) {
        self._decode = _decode
    }

    @usableFromInline
    func callAsFunction(
        _ decoder: inout any Decoder & ~Escapable,
        with context: inout Context,
    ) throws(DecodingError) -> Out {
        return try _decode(&decoder, &context)
    }
}

extension ContainerValueDecoder where Context == Void {

    @inlinable
    @inline(always)
    public static func decode(
        _ body: @escaping (inout any Decoder & ~Escapable) throws(DecodingError) -> Out
    ) -> ContainerValueDecoder<Out, Context> {
        return .init { decoder, _ throws(DecodingError) in
            try body(&decoder)
        }
    }

    @inlinable
    @inline(always)
    public static func decode<Element>(_ type: [Element].Type) -> ContainerValueDecoder<[Element], Context>
    where Element: Decodable, Element.DecodingContext == Void {
        return .init { decoder, _ throws(DecodingError) in
            try decoder.decode(type)
        }
    }

    @inlinable
    @inline(always)
    public static func decode<let size: Int, Element>(
        _ type: InlineArray<size, Element>.Type
    ) -> ContainerValueDecoder<InlineArray<size, Element>, Context>
    where Element: Decodable, Element.DecodingContext == Void {
        return .init { decoder, _ throws(DecodingError) in
            try decoder.decode(type)
        }
    }

    @inlinable
    @inline(always)
    public static func decode<K, V>(_ type: [K: V].Type) -> ContainerValueDecoder<[K: V], Context>
    where K: CodingKeyRepresentable, V: Decodable, V.DecodingContext == Void {
        return .init { decoder, _ throws(DecodingError) in
            try decoder.decode(type)
        }
    }

    @inlinable
    @inline(always)
    public static func decode<K, V>(
        _ type: KeyValuePairs<K, V>.Type
    ) -> ContainerValueDecoder<KeyValuePairs<K, V>, Context>
    where K: CodingKeyRepresentable, V: Decodable, V.DecodingContext == Void {
        return .init { decoder, _ throws(DecodingError) in
            try decoder.decode(type)
        }
    }

    @inlinable
    @inline(always)
    public static func decode<K: CodingKey, T: ~Copyable>(
        keyedBy type: K.Type,
        body: @escaping (inout AnyKeyedDecodingContainer<K>) throws(DecodingError) -> T,
    ) -> ContainerValueDecoder<T, Context> {
        return .init { decoder, _ throws(DecodingError) in
            try decoder.decode(keyedBy: type, body: body)
        }
    }

    @inlinable
    @inline(always)
    public static func decode<T: ~Copyable>(
        body: @escaping (inout AnyUnkeyedDecodingContainer) throws(DecodingError) -> T
    ) -> ContainerValueDecoder<T, Context> {
        return .init { decoder, _ throws(DecodingError) in
            try decoder.decode(body: body)
        }
    }
}

extension ContainerValueDecoder where Context: ~Copyable & ~Escapable {

    @inlinable
    @inline(always)
    public static func decode(
        _ body: @escaping (inout any Decoder & ~Escapable, inout Context) throws(DecodingError) -> Out
    ) -> ContainerValueDecoder<Out, Context> {
        return .init { decoder, context throws(DecodingError) in
            try body(&decoder, &context)
        }
    }

    @inlinable
    @inline(always)
    public static func decode(_ type: Out.Type) -> ContainerValueDecoder<Out, Context>
    where Out: Decodable, Out.DecodingContext == Context {
        return .init { decoder, context throws(DecodingError) in
            try decoder.decode(type, with: &context)
        }
    }

    @inlinable
    @inline(always)
    @_disfavoredOverload
    public static func decode(_ type: Out.Type) -> ContainerValueDecoder<Out, Context>
    where Out: Decodable, Out.DecodingContext == Void {
        return .init { decoder, _ throws(DecodingError) in
            try decoder.decode(type)
        }
    }

}
