public import struct Foundation::Date

package extension JSONParser {
    @usableFromInline
    @_lifetime(self: copy self)
    mutating func decode(_: Date.Type) throws(DecodingError) -> Date {
        switch options.value.dateDecodingStrategy {
        case .deferredToDate:
            return Date(timeIntervalSinceReferenceDate: try decode(Double.self))

        case .secondsSince1970:
            return Date(timeIntervalSince1970: try decode(Double.self))

        case .millisecondsSince1970:
            return Date(timeIntervalSince1970: try decode(Double.self) / 1000)

        case .iso8601:
            let string = try decode(String.self)
            guard let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string) else {
                throw .dataCorrupted(
                    at: state.codingPath,
                    debugDescription: "Expected date string to be ISO8601-formatted.",
                    sourceLocation: state.reader.location(),
                )
            }
            return date

        case .formatted(let formatter):
            let string = try decode(String.self)
            guard let date = formatter.date(from: string) else {
                throw .dataCorrupted(
                    at: state.codingPath,
                    debugDescription: "Expected date string to be \(formatter.dateFormat ?? "custom")-formatted.",
                    sourceLocation: state.reader.location(),
                )
            }
            return date

        case .custom(let custom):
            return try withAnyDecoder { decoder throws(DecodingError) in
                try custom(&decoder)
            }
        }
    }
}
