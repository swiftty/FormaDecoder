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
        // Keyed containers usually have a handful of properties. Parallel key
        // and decoder arrays avoid the allocation and hashing of dictionaries,
        // and searching the keys does not retain the type-erased decoders.
        var keys = UniqueArray<Key>(minimumCapacity: 8)
        var decoders = UniqueArray<ContainerValueDecoder<Any, Context>>(minimumCapacity: 8)
        func insert<Ti>(_ prop: (key: Key, value: ContainerValueDecoder<Ti, Context>)) {
            keys.append(prop.key)
            decoders.append(
                ContainerValueDecoder { decoder, context throws(DecodingError) in
                    try prop.value(&decoder, with: &context)
                }
            )
        }
        repeat insert(each props)

        let keyDecodingStrategy = options.value.keyDecodingStrategy

        var results = UniqueArray<Any?>(repeating: nil, count: keys.count)
        var nextKeyIndex = 0
        var isInitial = true
        while try state.reader.expectDictionaryInfix(initial: isInitial) >> .dataCorrupted(codingPath: state.codingPath)
        {
            defer { isInitial = false }

            let stringKey =
                try state.reader.parseStringOrIdentifierValue()
                >> .typeMismatch(expectedTypeDescription: "string", codingPath: state.codingPath)

            let hintKey: AnyCodingKey
            switch keyDecodingStrategy {
            case .useDefaultKeys:
                hintKey = AnyCodingKey(stringValue: stringKey)

            case .convertFromSnakeCase:
                hintKey = AnyCodingKey(stringValue: stringKey.lowerCamelCaseFromSnakeCase())

            case .custom(let converter):
                // Only custom strategies observe the coding path, so avoid
                // building a new path for the common strategies.
                hintKey = AnyCodingKey(converter(state.codingPath.appending(.stringKey(stringKey))))
            }

            state.push(.init(key: hintKey))
            defer { state.pop() }

            try state.reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: state.codingPath)

            guard let key = hintKey.convert(to: Key.self) else {
                try state.reader.skipValue() >> .dataCorrupted(codingPath: state.codingPath)
                continue
            }

            // Properties and encoded keys usually appear in the same order.
            // Check the next expected key first and only search when needed.
            let index: Int?
            if nextKeyIndex < keys.count,
                keys[nextKeyIndex].stringValue == key.stringValue,
                keys[nextKeyIndex].intValue == key.intValue
            {
                index = nextKeyIndex
                nextKeyIndex += 1
            } else {
                index = keys.firstIndex(where: {
                    $0.stringValue == key.stringValue && $0.intValue == key.intValue
                })
            }

            guard let index else {
                try state.reader.skipValue() >> .dataCorrupted(codingPath: state.codingPath)
                continue
            }

            let valueDecoder = decoders[index]
            var valueParser = JSONParser(state: state, options: options)
            let value = try valueParser.withAnyDecoder { parser throws(DecodingError) in
                try valueDecoder(&parser, with: &context)
            }
            results[index] = value
            state = valueParser.state
        }

        func cast<Ti>(_ type: Key, _ index: inout Int) throws(DecodingError) -> Ti {
            let stored = results[index]
            index += 1
            // A single conditional cast covers both the type check and the
            // conversion. A missing value stays nil and therefore still fails
            // for non-optional properties while producing nil for optionals.
            guard let value = stored as? Ti else {
                throw .dataCorrupted(
                    at: state.codingPath.appending(.init(key: type)),
                    debugDescription:
                        "Expected a value for key \(String(reflecting: type.stringValue)), but the key was not found.",
                    sourceLocation: state.reader.location(),
                )
            }
            return value
        }

        var castIndex = 0
        return body(repeat try cast((each props).key, &castIndex))
    }
}

// MARK: -
extension UniqueArray {
    @inlinable
    @inline(always)
    func firstIndex(where condition: (Element) -> Bool) -> Index? {
        for i in indices where condition(self[i]) {
            return i
        }
        return nil
    }
}
