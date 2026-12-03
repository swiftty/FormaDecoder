import Foundation

extension JSONParser {
    @usableFromInline
    @_lifetime(self: copy self)
    package mutating func decode<Key: CodingKey, T: ~Copyable>(
        keyedBy type: Key.Type,
        body: (inout AnyKeyedDecodingContainer<Key>) throws(DecodingError) -> T,
    ) throws(DecodingError) -> T {
        _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: state.codingPath)
        try state.reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: state.codingPath)

        var container = AnyKeyedDecodingContainer<Key>(state: state, options: options)
        let result = try body(&container)

        self = container.parser()
        return result
    }
}

public struct AnyKeyedDecodingContainer<Key: CodingKey>: JSONKeyedDecodingContainer<Key>, ~Copyable, ~Escapable {
    @usableFromInline
    var state: JSONParser.ParsingState

    @usableFromInline
    var options: Ref<JSONDecoder.Options>

    @usableFromInline
    @_lifetime(copy state, copy options)
    init(state: consuming JSONParser.ParsingState, options: consuming Ref<JSONDecoder.Options>) {
        self.state = state
        self.options = options
    }

    @usableFromInline
    @_lifetime(copy self)
    consuming func parser() -> JSONParser {
        JSONParser(state: state, options: options)
    }
}

extension AnyKeyedDecodingContainer {

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<each T, U: ~Copyable>(
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Void>)),
    ) throws(DecodingError) -> U {
        var context: Void = ()
        return try decode(with: &context, to: body, (repeat each props))
    }

    @_lifetime(self: copy self)
    public mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
        with context: inout Context,
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Context>)),
    ) throws(DecodingError) -> U {
        var decoders: [HashableKey: ContainerValueDecoder<Any, Context>] = [:]
        func insert<Ti>(_ prop: (key: Key, value: ContainerValueDecoder<Ti, Context>)) {
            decoders[HashableKey(rawValue: prop.key)] = ContainerValueDecoder {
                decoder, context throws(DecodingError) in
                try prop.value(&decoder, with: &context)
            }
        }
        repeat insert(each props)

        let transformKey = options.value.keyDecodingStrategy.converter

        var results: [HashableKey: Any] = [:]
        var isInitial = true
        while try state.reader.expectDictionaryInfix(initial: isInitial) >> .dataCorrupted(codingPath: state.codingPath)
        {
            defer { isInitial = false }

            let stringKey =
                try state.reader.parseStringOrIdentifierValue()
                >> .typeMismatch(expectedTypeDescription: "string", codingPath: state.codingPath)

            let hintKey = transformKey(stringKey, state.codingPath.appending(.stringKey(stringKey)))

            state.push(.init(key: hintKey))
            defer { state.pop() }

            try state.reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: state.codingPath)

            guard let key = hintKey.convert(to: Key.self).map(HashableKey.init),
                let decoder = decoders[key]
            else {
                try state.reader.skipValue() >> .dataCorrupted(codingPath: state.codingPath)
                continue
            }

            var valueParser = JSONParser(state: state, options: options)
            let value = try valueParser.withAnyDecoder { parser throws(DecodingError) in
                try decoder(&parser, with: &context)
            }
            results[key] = value
            state = valueParser.state
        }

        func cast<Ti>(_ type: Key) throws(DecodingError) -> Ti {
            let key = HashableKey(rawValue: type)
            guard let value = results[key] else {
                var codingPath = state.codingPath
                codingPath.append(.init(key: type))
                throw .dataCorrupted(
                    at: codingPath,
                    debugDescription:
                        "Expected a value for key \(String(reflecting: type.stringValue)), but the key was not found.",
                    sourceLocation: state.reader.location(),
                )
            }
            return value as! Ti
        }

        return try body(repeat cast((each props).key))
    }

    @usableFromInline
    struct HashableKey: Hashable {
        @usableFromInline
        var rawValue: Key

        @usableFromInline
        static func == (lhs: Self, rhs: Self) -> Bool {
            return lhs.rawValue.stringValue == rhs.rawValue.stringValue
                && lhs.rawValue.intValue == rhs.rawValue.intValue
        }

        @usableFromInline
        func hash(into hasher: inout Hasher) {
            hasher.combine(rawValue.stringValue)
            hasher.combine(rawValue.intValue)
        }
    }
}
