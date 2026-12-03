import Testing
@testable import FormaDecoder

private enum CodingPathKey: String, CodingKey {
    case a
    case b
}

private struct CodingPathInner: Decodable {
    var b: Int

    init(b: Int) {
        self.b = b
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(keyedBy: CodingPathKey.self) { container throws(DecodingError) in
            try container.decode(to: CodingPathInner.init, ((.b, .decode(Int.self))))
        }
    }
}

private struct CodingPathOuter: Decodable {
    var a: CodingPathInner

    init(a: CodingPathInner) {
        self.a = a
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(keyedBy: CodingPathKey.self) { container throws(DecodingError) in
            try container.decode(to: CodingPathOuter.init, ((.a, .decode(CodingPathInner.self))))
        }
    }
}

@Test
func `test codingPath includes nested keyed components`() {
    let input = #"{"a": {"b": "value"}}"#
    let options = JSONDecoder.Options()
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    do {
        _ = try parser.decode(CodingPathOuter.self)
        Issue.record("Expected decoding to fail")
    } catch {
        #expect(error.codingPath.components == [.stringKey("a"), .stringKey("b")])
    }
}

@Test
func `test codingPath includes unkeyed index`() {
    let input = #"[1, "value"]"#
    let options = JSONDecoder.Options()
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    do {
        _ = try parser.decode([Int].self)
        Issue.record("Expected decoding to fail")
    } catch {
        #expect(error.codingPath.components == [.index(1)])
    }
}

@Test
func `test codingPath includes dictionary key`() {
    let input = #"{"a": "value"}"#
    let options = JSONDecoder.Options()
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    do {
        _ = try parser.decode([String: Int].self)
        Issue.record("Expected decoding to fail")
    } catch {
        #expect(error.codingPath.components == [.stringKey("a")])
    }
}

@Test
func `test codingPath includes integer dictionary key`() {
    let input = #"{"1": "value"}"#
    let options = JSONDecoder.Options()
    var parser = JSONParser(state: .init(reader: JSONReader(input)), options: Ref(options))
    do {
        _ = try parser.decode([Int: Int].self)
        Issue.record("Expected decoding to fail")
    } catch {
        #expect(error.codingPath.components == [.intKey(1)])
    }
}
