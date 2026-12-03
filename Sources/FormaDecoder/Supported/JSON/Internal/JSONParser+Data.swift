public import struct Foundation::Data

package extension JSONParser {
    @usableFromInline
    @_lifetime(self: copy self)
    mutating func decode(_: Data.Type) throws(DecodingError) -> Data {
        switch options.value.dataDecodingStrategy {
        case .deferredToData:
            return Data(try decode([UInt8].self))

        case .base64:
            let string = try decode(String.self)
            guard let data = Data(base64Encoded: string) else {
                throw .dataCorrupted(
                    at: state.codingPath,
                    debugDescription: "Encountered Data is not valid Base64.",
                    sourceLocation: state.reader.location(),
                )
            }
            return data

        case .custom(let custom):
            return try withAnyDecoder { decoder throws(DecodingError) in
                try custom(&decoder)
            }
        }
    }
}
