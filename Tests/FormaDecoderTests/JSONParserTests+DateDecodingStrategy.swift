import struct Foundation.Calendar
import struct Foundation.Date
import class Foundation.DateFormatter
import struct Foundation.Locale
import struct Foundation.TimeZone
import Testing
@testable import FormaDecoder

private enum DateKey: String, CodingKey {
    case date
    case value
}

private struct DateAndValue: Decodable, Equatable {
    var date: Date
    var value: Int

    init(date: Date, value: Int) {
        self.date = date
        self.value = value
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(keyedBy: DateKey.self) { container throws(DecodingError) in
            try container.decode(
                to: DateAndValue.init,
                (
                    (.date, .decode(Date.self)),
                    (.value, .decode(Int.self)),
                ),
            )
        }
    }
}

private func decodeDate(
    _ input: String,
    options: JSONDecoder.Options,
) throws(DecodingError) -> Date {
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    return try parser.decode(Date.self)
}

private func decodeDateAndValue(
    _ input: String,
    options: JSONDecoder.Options,
) throws(DecodingError) -> DateAndValue {
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    return try parser.decode(DateAndValue.self)
}

private func verifyDataCorrupted(
    sourceLocation: SourceLocation = #_sourceLocation,
    _ decode: () throws(DecodingError) -> Void,
) {
    do {
        try decode()
        Issue.record("Expected a data corruption error", sourceLocation: sourceLocation)
    } catch {
        guard case .dataCorrupted = error.kind else {
            Issue.record(
                "Expected a data corruption error, received \(error.kind)",
                sourceLocation: sourceLocation,
            )
            return
        }
    }
}

// MARK: - deferredToDate

@Test
private func `deferredToDate decodes a reference date timestamp`() throws {
    let date = try decodeDate("0", options: .init(dateDecodingStrategy: .deferredToDate))

    #expect(date == Date(timeIntervalSinceReferenceDate: 0))
}

@Test
private func `deferredToDate is the default strategy`() throws {
    let date = try decodeDate("1000", options: .init())

    #expect(date == Date(timeIntervalSinceReferenceDate: 1000))
}

// MARK: - secondsSince1970

@Test
private func `secondsSince1970 decodes a UNIX timestamp`() throws {
    let date = try decodeDate(
        "1704164645",
        options: .init(dateDecodingStrategy: .secondsSince1970),
    )

    #expect(date == Date(timeIntervalSince1970: 1_704_164_645))
}

// MARK: - millisecondsSince1970

@Test
private func `millisecondsSince1970 decodes a UNIX millisecond timestamp`() throws {
    let date = try decodeDate(
        "1704164645123",
        options: .init(dateDecodingStrategy: .millisecondsSince1970),
    )

    #expect(abs(date.timeIntervalSince1970 - 1_704_164_645.123) < 0.001)
}

// MARK: - iso8601

@Test
private func `iso8601 decodes an internet date time string`() throws {
    let date = try decodeDate(
        #""2024-01-02T03:04:05Z""#,
        options: .init(dateDecodingStrategy: .iso8601),
    )

    #expect(date == Date(timeIntervalSince1970: 1_704_164_645))
}

@Test
private func `iso8601 decodes fractional seconds`() throws {
    let date = try decodeDate(
        #""2024-01-02T03:04:05.123Z""#,
        options: .init(dateDecodingStrategy: .iso8601),
    )

    #expect(abs(date.timeIntervalSince1970 - 1_704_164_645.123) < 0.001)
}

@Test
private func `iso8601 rejects an invalid string`() {
    verifyDataCorrupted { () throws(DecodingError) -> Void in
        _ = try decodeDate(
            #""not a date""#,
            options: .init(dateDecodingStrategy: .iso8601),
        )
    }
}

@Test
private func `iso8601 rejects a non-string value`() {
    do {
        _ = try decodeDate("123", options: .init(dateDecodingStrategy: .iso8601))
        Issue.record("Expected a type mismatch error")
    } catch {
        guard case .typeMismatch(let expected, _) = error.kind else {
            Issue.record("Expected a type mismatch error, received \(error.kind)")
            return
        }
        #expect(expected == "string")
    }
}

// MARK: - formatted

@Test
private func `formatted decodes a string with the given formatter`() throws {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd"

    let date = try decodeDate(
        #""2024-01-02""#,
        options: .init(dateDecodingStrategy: .formatted(formatter)),
    )

    #expect(date == Date(timeIntervalSince1970: 1_704_153_600))
}

@Test
private func `formatted rejects a string that does not match the formatter`() {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd"

    verifyDataCorrupted { () throws(DecodingError) -> Void in
        _ = try decodeDate(
            #""01/02/2024""#,
            options: .init(dateDecodingStrategy: .formatted(formatter)),
        )
    }
}

// MARK: - custom

@Test
private func `custom decodes a date with the given closure`() throws {
    let options = JSONDecoder.Options(
        dateDecodingStrategy: .custom { decoder throws(DecodingError) in
            let string = try decoder.decode(String.self)
            guard let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string) else {
                throw DecodingError.dataCorrupted(debugDescription: "Invalid date: \(string)")
            }
            return date
        })

    let date = try decodeDate(#""2024-01-02T03:04:05Z""#, options: options)

    #expect(date == Date(timeIntervalSince1970: 1_704_164_645))
}

@Test
private func `custom advances the decoder`() throws {
    let options = JSONDecoder.Options(
        dateDecodingStrategy: .custom { decoder throws(DecodingError) in
            let string = try decoder.decode(String.self)
            guard let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string) else {
                throw DecodingError.dataCorrupted(debugDescription: "Invalid date: \(string)")
            }
            return date
        })

    let result = try decodeDateAndValue(
        #"{"date": "2024-01-02T03:04:05Z", "value": 7}"#,
        options: options,
    )

    #expect(
        result
            == DateAndValue(
                date: Date(timeIntervalSince1970: 1_704_164_645),
                value: 7,
            ))
}
