import Foundation
import Testing
@testable import FormaDecoder

private enum ContextKey: String, CodingKey {
    case a
    case b
    case c
}

/// A non-copyable decoding context shared by every value in a decode operation.
private struct ScaleContext: ~Copyable {
    var factor: Int
    var decodedCount: Int = 0

    mutating func nextScale() -> Int {
        defer { decodedCount += 1 }
        return factor + decodedCount
    }
}

private struct ContextualInt: Decodable, Equatable {
    typealias DecodingContext = ScaleContext

    let value: Int

    init(value: Int) {
        self.value = value
    }

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout ScaleContext,
    ) throws(DecodingError) {
        self.value = try decoder.decode(Int.self) * context.nextScale()
    }
}

private struct ContextualPair: Decodable, Equatable {
    typealias DecodingContext = ScaleContext

    let a: ContextualInt
    let b: ContextualInt
    let c: Int

    init(a: ContextualInt, b: ContextualInt, c: Int) {
        self.a = a
        self.b = b
        self.c = c
    }

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout ScaleContext,
    ) throws(DecodingError) {
        self = try decoder.decode(keyedBy: ContextKey.self) { container throws(DecodingError) in
            try container.decode(
                with: &context,
                to: ContextualPair.init,
                (
                    (.a, .decode(ContextualInt.self)),
                    (.b, .decode(ContextualInt.self)),
                    (.c, .decode(Int.self)),
                ),
            )
        }
    }
}

private struct ContextualArray: Decodable, Equatable {
    typealias DecodingContext = ScaleContext

    let values: [ContextualInt]

    init(values: [ContextualInt]) {
        self.values = values
    }

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout ScaleContext,
    ) throws(DecodingError) {
        self.values = try decoder.decode([ContextualInt].self, with: &context)
    }
}

private struct ContextualUnkeyedPair: Decodable, Equatable {
    typealias DecodingContext = ScaleContext

    let a: ContextualInt
    let b: ContextualInt

    init(a: ContextualInt, b: ContextualInt) {
        self.a = a
        self.b = b
    }

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout ScaleContext,
    ) throws(DecodingError) {
        self = try decoder.decode(body: { container throws(DecodingError) in
            try container.decode(
                with: &context,
                to: ContextualUnkeyedPair.init,
                (
                    (0, .decode(ContextualInt.self)),
                    (1, .decode(ContextualInt.self)),
                ),
            )
        })
    }
}

private struct CustomContextualValue: Decodable, Equatable {
    typealias DecodingContext = ScaleContext

    let value: Int

    init(value: Int) {
        self.value = value
    }

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout ScaleContext,
    ) throws(DecodingError) {
        self = try decoder.decode(keyedBy: ContextKey.self) { container throws(DecodingError) in
            try container.decode(
                with: &context,
                to: { (value: Int) in CustomContextualValue(value: value) },
                ((
                    .a,
                    .decode {
                        (decoder: inout any Decoder & ~Escapable, context: inout ScaleContext) throws(DecodingError)
                            -> Int in
                        let value = try decoder.decode(Int.self)
                        return value * (context.factor + 100)
                    },
                )),
            )
        }
    }
}

private struct BorrowedContext: ~Copyable & ~Escapable {
    var factor: Int

    @_lifetime(immortal)
    init(factor: Int) {
        self.factor = factor
    }
}

private struct NonEscapableLeaf: Decodable, Equatable {
    typealias DecodingContext = BorrowedContext

    let value: Int

    init(value: Int) {
        self.value = value
    }

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout BorrowedContext,
    ) throws(DecodingError) {
        self.value = try decoder.decode(Int.self) * context.factor
    }
}

private struct NonEscapableContextual: Decodable, Equatable {
    typealias DecodingContext = BorrowedContext

    let leaf: NonEscapableLeaf

    init(leaf: NonEscapableLeaf) {
        self.leaf = leaf
    }

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout BorrowedContext,
    ) throws(DecodingError) {
        self = try decoder.decode(keyedBy: ContextKey.self) { container throws(DecodingError) in
            try container.decode(
                with: &context,
                to: NonEscapableContextual.init(leaf:),
                ((.a, .decode(NonEscapableLeaf.self))),
            )
        }
    }
}

private func data(_ json: String) -> Data {
    Data(json.utf8)
}

// MARK: - Top-level decoding

@Test
private func `decode with context`() throws {
    let decoder = FormaDecoder.JSONDecoder()
    var context = ScaleContext(factor: 10)

    let value = try decoder.decode(
        ContextualInt.self,
        from: data("4"),
        with: &context,
    )

    #expect(value == ContextualInt(value: 40))
    #expect(context.decodedCount == 1)
}

@Test
private func `custom contextual value decoder`() throws {
    let decoder = FormaDecoder.JSONDecoder()
    var context = ScaleContext(factor: 10)

    let value = try decoder.decode(
        CustomContextualValue.self,
        from: data(#"{"a": 2}"#),
        with: &context,
    )

    #expect(value == CustomContextualValue(value: 220))
    #expect(context.decodedCount == 0)
}

@Test
private func `context is mutated across nested fields`() throws {
    let decoder = FormaDecoder.JSONDecoder()
    var context = ScaleContext(factor: 10)

    let value = try decoder.decode(
        ContextualPair.self,
        from: data(#"{"a": 1, "b": 2, "c": 3}"#),
        with: &context,
    )

    #expect(
        value
            == ContextualPair(
                a: ContextualInt(value: 10),
                b: ContextualInt(value: 22),
                c: 3,
            ))
    #expect(context.decodedCount == 2)
}

@Test
private func `nonescapable context`() throws {
    let decoder = FormaDecoder.JSONDecoder()
    var context = BorrowedContext(factor: 3)

    let value = try decoder.decode(
        NonEscapableContextual.self,
        from: data(#"{"a": 7}"#),
        with: &context,
    )

    #expect(value == NonEscapableContextual(leaf: NonEscapableLeaf(value: 21)))
}

// MARK: - Collections

@Test
private func `decode array with context`() throws {
    let decoder = FormaDecoder.JSONDecoder()
    var context = ScaleContext(factor: 2)

    let value = try decoder.decode(
        ContextualArray.self,
        from: data("[1, 2, 3]"),
        with: &context,
    )

    #expect(
        value
            == ContextualArray(values: [
                ContextualInt(value: 2),
                ContextualInt(value: 6),
                ContextualInt(value: 12),
            ]))
    #expect(context.decodedCount == 3)
}

@Test
private func `decode optional with context`() throws {
    var nullContext = ScaleContext(factor: 3)
    let null = try FormaDecoder.JSONDecoder().decode(
        Optional<ContextualInt>.self,
        from: data("null"),
        with: &nullContext,
    )
    #expect(null == nil)
    #expect(nullContext.decodedCount == 0)

    var valueContext = ScaleContext(factor: 3)
    let value = try FormaDecoder.JSONDecoder().decode(
        Optional<ContextualInt>.self,
        from: data("5"),
        with: &valueContext,
    )
    #expect(value == ContextualInt(value: 15))
    #expect(valueContext.decodedCount == 1)
}

@Test
private func `decode unkeyed container with context`() throws {
    let decoder = FormaDecoder.JSONDecoder()
    var context = ScaleContext(factor: 1)

    let value = try decoder.decode(
        ContextualUnkeyedPair.self,
        from: data("[2, 3]"),
        with: &context,
    )

    #expect(
        value
            == ContextualUnkeyedPair(
                a: ContextualInt(value: 2),
                b: ContextualInt(value: 6),
            ))
    #expect(context.decodedCount == 2)
}

// MARK: - Errors

@Test
private func `missing contextual key is a data corruption error`() throws {
    let decoder = FormaDecoder.JSONDecoder()
    var context = ScaleContext(factor: 1)

    do {
        _ = try decoder.decode(
            ContextualPair.self,
            from: data(#"{"a": 1, "b": 2}"#),
            with: &context,
        )
        Issue.record("Expected a data corruption error")
    } catch {
        guard case .dataCorrupted = (error as DecodingError).kind else {
            Issue.record("Expected a data corruption error, received \(error)")
            return
        }
    }
}
