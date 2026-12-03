import Testing
@testable import FormaDecoder

private enum StrategyKey: String, CodingKey {
    case oneTwoThree
    case single
    case alreadyCamel
    case oneTwo
    case outerValue
    case innerValue
    case outer
    case inner
}

/// A key whose raw string can be chosen at the call site.
private struct DynamicKey: CodingKey {
    var stringValue: String

    var intValue: Int? { nil }

    init(_ stringValue: String) {
        self.stringValue = stringValue
    }

    init?(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        return nil
    }
}

private func decodeKeyedValue<Key: CodingKey, T>(
    keyedBy type: Key.Type,
    in input: String,
    options: JSONDecoder.Options,
    _ body: (inout AnyKeyedDecodingContainer<Key>) throws -> T,
) throws(DecodingError) -> T {
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    return try parser.decode(keyedBy: type) {
        (container: inout AnyKeyedDecodingContainer<Key>) throws(DecodingError) -> T in
        do {
            return try body(&container)
        } catch let error as DecodingError {
            throw error
        } catch {
            throw .dataCorrupted(debugDescription: "Unexpected error: \(error)")
        }
    }
}

private func decodeStringIntDictionary(
    in input: String,
    options: JSONDecoder.Options,
) throws(DecodingError) -> [String: Int] {
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    return try parser.decode([String: Int].self)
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

// MARK: - useDefaultKeys

@Test
private func `useDefaultKeys keeps snake case keys unchanged`() {
    let options = JSONDecoder.Options(keyDecodingStrategy: .useDefaultKeys)

    verifyDataCorrupted { () throws(DecodingError) -> Void in
        _ = try decodeKeyedValue(
            keyedBy: StrategyKey.self,
            in: #"{"one_two_three": 1}"#,
            options: options,
        ) { container in
            try container.decode(
                to: { (oneTwoThree: Int) in oneTwoThree },
                (.oneTwoThree, .decode(Int.self)),
            )
        }
    }
}

@Test
private func `useDefaultKeys decodes keys as written`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .useDefaultKeys)

    let result = try decodeKeyedValue(
        keyedBy: StrategyKey.self,
        in: #"{"oneTwoThree": 1}"#,
        options: options,
    ) { container in
        try container.decode(
            to: { (oneTwoThree: Int) in oneTwoThree },
            (.oneTwoThree, .decode(Int.self)),
        )
    }

    #expect(result == 1)
}

// MARK: - convertFromSnakeCase

@Test
private func `convertFromSnakeCase converts keys to camel case`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)

    let result = try decodeKeyedValue(
        keyedBy: StrategyKey.self,
        in: #"{"one_two_three": 1, "single": 2, "alreadyCamel": 3}"#,
        options: options,
    ) { container in
        try container.decode(
            to: { (oneTwoThree: Int, single: Int, alreadyCamel: Int) in
                (oneTwoThree, single, alreadyCamel)
            },
            (
                (.oneTwoThree, .decode(Int.self)),
                (.single, .decode(Int.self)),
                (.alreadyCamel, .decode(Int.self)),
            ),
        )
    }

    #expect(result.0 == 1)
    #expect(result.1 == 2)
    #expect(result.2 == 3)
}

@Test
private func `convertFromSnakeCase preserves leading and trailing underscores`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)

    let result = try decodeKeyedValue(
        keyedBy: DynamicKey.self,
        in: #"{"_private_value_": 1, "__meta_data__": 2}"#,
        options: options,
    ) { container in
        try container.decode(
            to: { (privateValue: Int, metaValue: Int) in (privateValue, metaValue) },
            (
                (DynamicKey("_privateValue_"), .decode(Int.self)),
                (DynamicKey("__metaData__"), .decode(Int.self)),
            ),
        )
    }

    #expect(result.0 == 1)
    #expect(result.1 == 2)
}

@Test
private func `convertFromSnakeCase applies at every nesting level`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)

    let result = try decodeKeyedValue(
        keyedBy: StrategyKey.self,
        in: #"{"outer_value": {"inner_value": 7}}"#,
        options: options,
    ) { container in
        try container.decode(
            to: { (outerValue: Int) in outerValue },
            (
                .outerValue,
                .decode(keyedBy: StrategyKey.self) { container throws(DecodingError) in
                    try container.decode(
                        to: { (innerValue: Int) in innerValue },
                        (.innerValue, .decode(Int.self)),
                    )
                },
            ),
        )
    }

    #expect(result == 7)
}

@Test
private func `convertFromSnakeCase keeps the last value for keys that collide`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)

    let result = try decodeKeyedValue(
        keyedBy: StrategyKey.self,
        in: #"{"one_two": 1, "oneTwo": 2}"#,
        options: options,
    ) { container in
        try container.decode(
            to: { (oneTwo: Int) in oneTwo },
            (.oneTwo, .decode(Int.self)),
        )
    }

    #expect(result == 2)
}

@Test
private func `convertFromSnakeCase transforms dictionary keys`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)

    let values = try decodeStringIntDictionary(
        in: #"{"one_two": 1, "three_four_five": 2, "_private_value_": 3}"#,
        options: options,
    )

    #expect(
        values == [
            "oneTwo": 1,
            "threeFourFive": 2,
            "_privateValue_": 3,
        ])
}

// MARK: - custom

@Test
private func `custom strategy receives the full coding path`() throws {
    let options = JSONDecoder.Options(
        keyDecodingStrategy: .custom { path in
            switch path.components {
            case [.stringKey("OUTER")]:
                return DynamicKey("outer")
            case [.stringKey("outer"), .stringKey("INNER")]:
                return DynamicKey("inner")
            default:
                return DynamicKey("unexpected")
            }
        })

    let result = try decodeKeyedValue(
        keyedBy: StrategyKey.self,
        in: #"{"OUTER": {"INNER": 1}}"#,
        options: options,
    ) { container in
        try container.decode(
            to: { (outer: Int) in outer },
            (
                .outer,
                .decode(keyedBy: StrategyKey.self) { container throws(DecodingError) in
                    try container.decode(
                        to: { (inner: Int) in inner },
                        (.inner, .decode(Int.self)),
                    )
                },
            ),
        )
    }

    #expect(result == 1)
}

@Test
private func `custom strategy transforms dictionary keys`() throws {
    let options = JSONDecoder.Options(
        keyDecodingStrategy: .custom { path in
            guard case .stringKey(let rawKey) = path.components.last else {
                return DynamicKey("unexpected")
            }
            return DynamicKey(rawKey.uppercased())
        })

    let values = try decodeStringIntDictionary(
        in: #"{"one": 1, "two": 2}"#,
        options: options,
    )

    #expect(values == ["ONE": 1, "TWO": 2])
}
