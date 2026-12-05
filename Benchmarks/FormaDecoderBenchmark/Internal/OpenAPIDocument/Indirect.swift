package import protocol Swift::Decodable
package import protocol Swift::Decoder
package import FormaDecoderMacros

package struct Indirect<T> {
    var value: T { values[0] }

    private var values: [T]
}

extension Indirect: CustomReflectable {
    package var customMirror: Mirror {
        Mirror(reflecting: value)
    }
}

extension Indirect: Equatable where T: Equatable {}
extension Indirect: Hashable where T: Hashable {}

extension Indirect: CustomStringConvertible where T: CustomStringConvertible {
    package var description: String { value.description }
}

extension Indirect: CustomDebugStringConvertible where T: CustomDebugStringConvertible {
    package var debugDescription: String { value.debugDescription }
}

extension Indirect: FormaDecoder::Decodable where T: FormaDecoder::Decodable {
    package typealias DecodingContext = T.DecodingContext

    package init(
        from decoder: inout some FormaDecoder::Decoder & ~Escapable,
        context: inout DecodingContext,
    ) throws(FormaDecoder::DecodingError) {
        values = [try decoder.decode(T.self, with: &context)]
    }
}

extension Indirect: Swift::Decodable where T: Swift::Decodable {
    package init(from decoder: any Swift::Decoder) throws {
        values = [try T(from: decoder)]
    }
}
