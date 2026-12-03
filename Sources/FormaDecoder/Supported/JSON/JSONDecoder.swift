public import struct Foundation::Data
public import struct Foundation::Date
public import class Foundation::DateFormatter

public struct JSONDecoder: ~Copyable, ~Escapable {
    public struct Options: Sendable {
        /// The strategies available for formatting dates when decoding them from JSON.
        public enum DateDecodingStrategy: Sendable {

            /// Defer to `Date` for decoding. This is the default strategy.
            case deferredToDate

            /// Decode the `Date` as a UNIX timestamp from a JSON number.
            case secondsSince1970

            /// Decode the `Date` as UNIX millisecond timestamp from a JSON number.
            case millisecondsSince1970

            /// Decode the `Date` as an ISO-8601-formatted string (in RFC 3339 format).
            @available(macOS 10.12, iOS 10.0, watchOS 3.0, tvOS 10.0, *)
            case iso8601

            /// Decode the `Date` as a string parsed by the given formatter.
            case formatted(DateFormatter)

            /// Decode the `Date` as a custom value decoded by the given closure.
            case custom(@Sendable (_ decoder: inout any Decoder & ~Escapable) throws(DecodingError) -> Date)
        }

        /// The strategies for decoding raw data.
        public enum DataDecodingStrategy: Sendable {

            /// Defer to `Data` for decoding.
            case deferredToData

            /// Decode the `Data` from a Base64-encoded string. This is the default strategy.
            case base64

            /// Decode the `Data` as a custom value decoded by the given closure.
            case custom(@Sendable (_ decoder: inout any Decoder & ~Escapable) throws(DecodingError) -> Data)
        }

        /// The values that determine how to decode a type's coding keys from JSON keys.
        ///
        /// > Note:
        /// > Key decoding strategies other than ``useDefaultKeys`` may have a noticeable performance cost because those strategies may inspect and transform each key.
        public enum KeyDecodingStrategy: Sendable {
            /// Use the keys specified by each type. This is the default strategy.
            case useDefaultKeys

            /// Convert from "snake_case_keys" to "camelCaseKeys" before attempting to match a key with the one specified by each type.
            ///
            /// The conversion to upper case uses `Locale.system`, also known as the ICU "root" locale. This means the result is consistent regardless of the current user's locale and language preferences.
            ///
            /// Converting from snake case to camel case:
            /// 1. Capitalizes the word starting after each `_`
            /// 2. Removes all `_`
            /// 3. Preserves starting and ending `_` (as these are often used to indicate private variables or other metadata).
            /// For example, `one_two_three` becomes `oneTwoThree`. `_one_two_three_` becomes `_oneTwoThree_`.
            ///
            /// - Note: Using a key decoding strategy has a nominal performance cost, as each string key has to be inspected for the `_` character.
            case convertFromSnakeCase

            /// Provide a custom conversion from the key in the encoded JSON to the keys specified by the decoded types.
            /// The full path to the current decoding position is provided for context (in case you need to locate this key within the payload). The returned key is used in place of the last component in the coding path before decoding.
            /// If the result of the conversion is a duplicate key, then only one value will be present in the container for the type to decode from.
            case custom(@Sendable (CodingPath) -> any CodingKey)
        }

        /// The strategy used when decoding dates from part of a JSON object.
        public var dateDecodingStrategy: DateDecodingStrategy = .deferredToDate

        /// The strategy that a decoder uses to decode raw data.
        ///
        /// Defaults to `.base64`.
        public var dataDecodingStrategy: DataDecodingStrategy = .base64

        /// A value that determines how to decode a type's coding keys from JSON keys.
        ///
        /// Defaults to `.useDefaultKeys`.
        public var keyDecodingStrategy: KeyDecodingStrategy = .useDefaultKeys

        public init(
            dateDecodingStrategy: DateDecodingStrategy = .deferredToDate,
            dataDecodingStrategy: DataDecodingStrategy = .base64,
            keyDecodingStrategy: KeyDecodingStrategy = .useDefaultKeys,
        ) {
            self.dateDecodingStrategy = dateDecodingStrategy
            self.dataDecodingStrategy = dataDecodingStrategy
            self.keyDecodingStrategy = keyDecodingStrategy
        }
    }

    public var options: Options

    @_lifetime(immortal)
    public init(options: Options = .init()) {
        self.options = options
    }

    public consuming func decode<T: ~Copyable>(
        _ type: T.Type,
        from data: Data,
    ) throws(DecodingError) -> T
    where T: Decodable, T.DecodingContext == Void {
        var parser = JSONParser(state: .init(reader: .init(data: data, isKnownUTF8: true)), options: Ref(options))
        return try parser.decode(type)
    }

    public consuming func decode<T: ~Copyable>(
        _ type: T.Type,
        from data: Data,
        with context: inout T.DecodingContext,
    ) throws(DecodingError) -> T
    where T: Decodable {
        var parser = JSONParser(state: .init(reader: .init(data: data, isKnownUTF8: true)), options: Ref(options))
        return try parser.decode(type, with: &context)
    }
}

// MARK: -

extension JSONDecoder.Options.KeyDecodingStrategy {
    var converter: (String, CodingPath) -> AnyCodingKey {
        switch self {
        case .useDefaultKeys:
            return { input, _ in
                AnyCodingKey(stringValue: input)
            }

        case .convertFromSnakeCase:
            return { input, _ in
                guard let firstNonUnderscore = input.firstIndex(where: { $0 != "_" }) else {
                    return AnyCodingKey(stringValue: input)
                }

                var lastNonUnderscore = input.index(before: input.endIndex)
                while lastNonUnderscore > firstNonUnderscore, input[lastNonUnderscore] == "_" {
                    lastNonUnderscore = input.index(before: lastNonUnderscore)
                }

                let camelCase = input[firstNonUnderscore...lastNonUnderscore]
                    .split(separator: "_")
                    .enumerated()
                    .map { index, part in
                        index == 0 ? String(part) : part.capitalized
                    }
                    .joined()

                let leadingUnderscores = input[..<firstNonUnderscore]
                let trailingUnderscores = input[input.index(after: lastNonUnderscore)...]
                return AnyCodingKey(stringValue: leadingUnderscores + camelCase + trailingUnderscores)
            }

        case .custom(let custom):
            return { _, codingPath in
                return AnyCodingKey(custom(codingPath))
            }
        }
    }
}
