public import struct Foundation::CGFloat

@usableFromInline
package struct JSONParser: Decoder, ~Escapable {
    @usableFromInline
    package var codingPath: CodingPath {
        borrow {
            state.codingPath
        }
    }

    @usableFromInline
    var state: ParsingState

    @usableFromInline
    var options: Ref<JSONDecoder.Options>

    @_lifetime(copy state, copy options)
    init(state: consuming ParsingState, options: Ref<JSONDecoder.Options>) {
        self.state = state
        self.options = options
    }
}

extension JSONParser {
    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func withAnyDecoder<R: ~Copyable, E: Error>(
        _ body: (inout any Decoder & ~Escapable) throws(E) -> R
    ) throws(E) -> R {
        var decoder: any Decoder & ~Escapable = self
        do {
            let result = try body(&decoder)
            self = decoder as! JSONParser
            return result
        } catch {
            self = decoder as! JSONParser
            throw error
        }
    }
}

package extension JSONParser {
    @usableFromInline
    @_lifetime(self: copy self)
    mutating func decode<T>(_ type: T.Type, with context: inout T.DecodingContext) throws(DecodingError) -> T
    where T: Decodable, T: ~Copyable {
        try T.init(from: &self, context: &context)
    }

    @usableFromInline
    @_lifetime(self: copy self)
    mutating func decode<Element>(
        _ type: [Element].Type,
        with context: inout Element.DecodingContext,
    ) throws(DecodingError) -> [Element]
    where Element: Decodable {
        _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: state.codingPath)
        try state.reader.parseArrayBeginning() >> .dataCorrupted(codingPath: state.codingPath)

        guard try state.reader.expectArrayInfix(initial: true) >> .dataCorrupted(codingPath: state.codingPath) else {
            return []
        }

        var result: [Element] = []

        repeat {
            state.push(.index(result.count))
            defer { state.pop() }

            let value = try decode(Element.self, with: &context)
            result.append(value)
        } while try state.reader.expectArrayInfix(initial: false) >> .dataCorrupted(codingPath: state.codingPath)

        return result
    }

    @usableFromInline
    @_lifetime(self: copy self)
    mutating func decode<let size: Int, Element>(
        _ type: InlineArray<size, Element>.Type,
        with context: inout Element.DecodingContext,
    ) throws(DecodingError) -> InlineArray<size, Element>
    where Element: Decodable {
        _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: state.codingPath)
        try state.reader.parseArrayBeginning() >> .dataCorrupted(codingPath: state.codingPath)

        let result = try InlineArray<size, Element>({ (index: Int) throws(DecodingError) -> Element in
            state.push(.index(index))
            defer { state.pop() }

            guard try state.reader.expectArrayInfix(initial: index == 0) >> .dataCorrupted(codingPath: state.codingPath)
            else {
                throw .dataCorrupted(
                    at: state.codingPath,
                    debugDescription: "Expected \(size) elements for \(type), but the array ended early.",
                    sourceLocation: state.reader.location(),
                )
            }

            return try decode(Element.self, with: &context)
        })

        guard try state.reader.expectArrayInfix(initial: result.isEmpty) >> .dataCorrupted(codingPath: state.codingPath)
        else {
            return result
        }

        throw .dataCorrupted(
            at: state.codingPath,
            debugDescription: "Expected \(size) elements for \(type), but the array contains more.",
            sourceLocation: state.reader.location(),
        )
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: [Key: Value].Type,
        with context: inout Value.DecodingContext,
    ) throws(DecodingError) -> [Key: Value]
    where Key: CodingKeyRepresentable, Value: Decodable {
        try decodeDictionary(Key.self, with: &context)
    }

    @usableFromInline
    @_lifetime(self: copy self)
    mutating func decodeDictionary<Key, Value>(
        _ keyType: Key.Type,
        with context: inout Value.DecodingContext,
    ) throws(DecodingError) -> [Key: Value]
    where Key: CodingKeyRepresentable, Value: Decodable {
        _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: state.codingPath)
        try state.reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: state.codingPath)

        var result: [Key: Value] = [:]
        guard try state.reader.expectDictionaryInfix(initial: true) >> .dataCorrupted(codingPath: state.codingPath)
        else {
            return result
        }

        let keyDecodingStrategy = options.value.keyDecodingStrategy

        repeat {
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

            guard let key = Key(codingKey: hintKey) else {
                throw .dataCorrupted(
                    at: state.codingPath,
                    debugDescription: "Invalid dictionary key: \(String(reflecting: stringKey))",
                    sourceLocation: state.reader.location(),
                )
            }

            try state.reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: state.codingPath)

            let value = try decode(Value.self, with: &context)
            result[key] = value
        } while try state.reader.expectDictionaryInfix(initial: false) >> .dataCorrupted(codingPath: state.codingPath)

        return result
    }

    @usableFromInline
    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: KeyValuePairs<Key, Value>.Type,
        with context: inout Value.DecodingContext,
    ) throws(DecodingError) -> KeyValuePairs<Key, Value>
    where Key: CodingKeyRepresentable, Value: Decodable {
        func asKeyValuePairs(_ array: [(Key, Value)]) -> KeyValuePairs<Key, Value> {
            let f = unsafeBitCast(
                KeyValuePairs<Key, Value>.init(dictionaryLiteral:) as ((Key, Value)...) -> KeyValuePairs<Key, Value>,
                to: (([(Key, Value)]) -> KeyValuePairs<Key, Value>).self,
            )

            return f(array)
        }

        _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: state.codingPath)
        try state.reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: state.codingPath)

        guard try state.reader.expectDictionaryInfix(initial: true) >> .dataCorrupted(codingPath: state.codingPath)
        else {
            return [:]
        }

        let keyDecodingStrategy = options.value.keyDecodingStrategy
        var result: [(Key, Value)] = []

        repeat {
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

            guard let key = Key(codingKey: hintKey) else {
                throw .dataCorrupted(
                    at: state.codingPath,
                    debugDescription: "Invalid dictionary key: \(String(reflecting: stringKey))",
                    sourceLocation: state.reader.location(),
                )
            }

            try state.reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: state.codingPath)

            let value = try decode(Value.self, with: &context)
            result.append((key, value))
        } while try state.reader.expectDictionaryInfix(initial: false) >> .dataCorrupted(codingPath: state.codingPath)

        return asKeyValuePairs(result)
    }
}

package extension JSONParser {
    @usableFromInline
    @_lifetime(self: copy self)
    mutating func decode(_: Bool.Type) throws(DecodingError) -> Bool {
        _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: state.codingPath)
        return try state.reader.parseBool()
            >> .typeMismatch(expectedTypeDescription: "boolean", codingPath: state.codingPath)
    }

    @usableFromInline
    @_lifetime(self: copy self)
    mutating func decode(_: String.Type) throws(DecodingError) -> String {
        _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: state.codingPath)
        return try state.reader.parseStringValue()
            >> .typeMismatch(expectedTypeDescription: "string", codingPath: state.codingPath)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: Int.Type) throws(DecodingError) -> Int {
        try _decodeInteger(Int.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: Int8.Type) throws(DecodingError) -> Int8 {
        try _decodeInteger(Int8.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: Int16.Type) throws(DecodingError) -> Int16 {
        try _decodeInteger(Int16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: Int32.Type) throws(DecodingError) -> Int32 {
        try _decodeInteger(Int32.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: Int64.Type) throws(DecodingError) -> Int64 {
        try _decodeInteger(Int64.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: Int128.Type) throws(DecodingError) -> Int128 {
        try _decodeInteger(Int128.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: UInt.Type) throws(DecodingError) -> UInt {
        try _decodeInteger(UInt.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: UInt8.Type) throws(DecodingError) -> UInt8 {
        try _decodeInteger(UInt8.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: UInt16.Type) throws(DecodingError) -> UInt16 {
        try _decodeInteger(UInt16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: UInt32.Type) throws(DecodingError) -> UInt32 {
        try _decodeInteger(UInt32.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: UInt64.Type) throws(DecodingError) -> UInt64 {
        try _decodeInteger(UInt64.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: UInt128.Type) throws(DecodingError) -> UInt128 {
        try _decodeInteger(UInt128.self)
    }

    @usableFromInline
    @_lifetime(self: copy self)
    mutating func _decodeInteger<T: FixedWidthInteger>(
        _ type: T.Type
    ) throws(DecodingError) -> T {
        _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: state.codingPath)

        let result =
            try state.reader.parseInteger(as: type)
            >> .typeMismatch(expectedTypeDescription: "\(T.self)", codingPath: state.codingPath)
        switch result {
        case .value(let value):
            return value

        case .maybeFloatingPoint(hint: let hint):
            let double: JSONReader.FloatingPointResult<Double>
            switch hint {
            case nil:
                double =
                    try state.reader.parseFloatingPoint(as: Double.self)
                    >> .typeMismatch(expectedTypeDescription: "\(T.self)", codingPath: state.codingPath)

            case .infinity(let negative, let end):
                state.reader.cursor = end
                double = .value(negative ? -.infinity : .infinity)

            case .nan(_, let end):
                state.reader.cursor = end
                double = .value(.nan)
            }

            switch double {
            case .value(let double):
                guard let integer = T(exactly: double) else {
                    throw .dataCorrupted(
                        at: state.codingPath,
                        debugDescription: "Invalid number: \(String(double))",
                        sourceLocation: state.reader.location(),
                    )
                }

                if double.magnitude >= Double(sign: .plus, exponent: Double.significandBitCount + 1, significand: 1) {
                    throw .dataCorrupted(
                        at: state.codingPath,
                        debugDescription: "Invalid number: \(String(double))",
                        sourceLocation: state.reader.location(),
                    )
                }

                return integer

            case .outOfRange(let received):
                throw state.buildNumberOutOfRangeError(expected: type, received: received)
            }

        case .outOfRange(let received):
            throw state.buildNumberOutOfRangeError(expected: type, received: received)
        }
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: Float.Type) throws(DecodingError) -> Float {
        try _decodeFloatingPoint(Float.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: Double.Type) throws(DecodingError) -> Double {
        try _decodeFloatingPoint(Double.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: CGFloat.Type) throws(DecodingError) -> CGFloat {
        try _decodeFloatingPoint(CGFloat.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode(_: Float16.Type) throws(DecodingError) -> Float16 {
        try _decodeFloatingPoint(Float16.self)
    }

    @usableFromInline
    @_lifetime(self: copy self)
    mutating func _decodeFloatingPoint<T: BinaryFloatingPoint>(
        _ type: T.Type
    ) throws(DecodingError) -> T {
        _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: state.codingPath)

        let result =
            try state.reader.parseFloatingPoint(as: type)
            >> .typeMismatch(expectedTypeDescription: "\(T.self)", codingPath: state.codingPath)
        switch result {
        case .value(let value):
            return value

        case .outOfRange(let received):
            throw state.buildNumberOutOfRangeError(expected: type, received: received)
        }
    }

    @usableFromInline
    @_lifetime(self: copy self)
    mutating func decodeNil() throws(DecodingError) -> Bool {
        let ch = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: state.codingPath)
        guard ch == ._n else {
            return false
        }

        try state.reader.parseNull() >> .typeMismatch(expectedTypeDescription: "null", codingPath: state.codingPath)
        return true
    }
}

extension JSONParser {

    @usableFromInline
    struct ParsingState: ~Escapable {
        @usableFromInline
        var reader: JSONReader

        @usableFromInline
        var depth: Int

        @usableFromInline
        var codingPath: CodingPath

        @usableFromInline
        var isEOF: Bool {
            reader.source.isEOF(reader.cursor)
        }

        @usableFromInline
        @_lifetime(copy reader)
        init(reader: consuming JSONReader, depth: Int = 0, codingPath: CodingPath = .init()) {
            self.reader = reader
            self.depth = depth
            self.codingPath = codingPath
        }

        @usableFromInline
        mutating func push(_ component: CodingPath.Component) {
            codingPath.append(component)
        }

        @usableFromInline
        mutating func pop() {
            codingPath.removeLast()
        }

        @usableFromInline
        func buildNumberOutOfRangeError(
            expected type: Any.Type,
            received: String,
        ) -> DecodingError {
            .dataCorrupted(
                at: codingPath,
                debugDescription: "Parsed JSON number <\(received)> does not fit in \(type).",
                sourceLocation: reader.location(),
            )
        }
    }
}
