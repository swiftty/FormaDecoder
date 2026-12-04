import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import SwiftSyntaxMacrosGenericTestSupport
import Testing
@testable import FormaDecoderMacroPlugin

private let macros: [String: any Macro.Type] = [
    "Decodable": DecodableMacro.self
]

// MARK: - Expansion

@Test
private func `single stored property`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Foo {
            let value: Int
        }
        """,
        expandedSource: """
            struct Foo {
                let value: Int
            }

            extension Foo: FormaDecoder::Decodable {
                init(
                    from decoder: inout some FormaDecoder::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(FormaDecoder::DecodingError) {
                    let __macro_local_5valuefMu_ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (__macro_local_5valuefMu_: Int) in
                                __macro_local_5valuefMu_
                            },
                            (
                                (.value, .decode(Int.self)),
                            ),
                        )
                    }
                    self.value = __macro_local_5valuefMu_
                }

                private enum CodingKeys: String, CodingKey {
                    case value
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `multiple stored properties`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Foo {
            let id: Int
            let name: String
        }
        """,
        expandedSource: """
            struct Foo {
                let id: Int
                let name: String
            }

            extension Foo: FormaDecoder::Decodable {
                init(
                    from decoder: inout some FormaDecoder::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(FormaDecoder::DecodingError) {
                    let (__macro_local_2idfMu_, __macro_local_4namefMu_) = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (__macro_local_2idfMu_: Int, __macro_local_4namefMu_: String) in
                                (__macro_local_2idfMu_, __macro_local_4namefMu_)
                            },
                            (
                                (.id, .decode(Int.self)),
                                (.name, .decode(String.self)),
                            ),
                        )
                    }
                    self.id = __macro_local_2idfMu_
                    self.name = __macro_local_4namefMu_
                }

                private enum CodingKeys: String, CodingKey {
                    case id
                    case name
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `empty structure`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Empty {}
        """,
        expandedSource: """
            struct Empty {}

            extension Empty: FormaDecoder::Decodable {
                init(
                    from decoder: inout some FormaDecoder::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(FormaDecoder::DecodingError) {
                }

                private enum CodingKeys: CodingKey {
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `computed and static properties are ignored`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Foo {
            var value: Int
            var observed: Int = 0 {
                didSet {}
            }

            var computed: Int {
                value * 2
            }

            static let shared = 0
        }
        """,
        expandedSource: """
            struct Foo {
                var value: Int
                var observed: Int = 0 {
                    didSet {}
                }

                var computed: Int {
                    value * 2
                }

                static let shared = 0
            }

            extension Foo: FormaDecoder::Decodable {
                init(
                    from decoder: inout some FormaDecoder::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(FormaDecoder::DecodingError) {
                    let (__macro_local_5valuefMu_, __macro_local_8observedfMu_) = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (__macro_local_5valuefMu_: Int, __macro_local_8observedfMu_: Int) in
                                (__macro_local_5valuefMu_, __macro_local_8observedfMu_)
                            },
                            (
                                (.value, .decode(Int.self)),
                                (.observed, .decode(Int.self)),
                            ),
                        )
                    }
                    self.value = __macro_local_5valuefMu_
                    self.observed = __macro_local_8observedfMu_
                }

                private enum CodingKeys: String, CodingKey {
                    case value
                    case observed
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `existing CodingKeys is reused`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Foo {
            let value: Int

            private enum CodingKeys: String, CodingKey {
                case value = "v"
            }
        }
        """,
        expandedSource: """
            struct Foo {
                let value: Int

                private enum CodingKeys: String, CodingKey {
                    case value = "v"
                }
            }

            extension Foo: FormaDecoder::Decodable {
                init(
                    from decoder: inout some FormaDecoder::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(FormaDecoder::DecodingError) {
                    let __macro_local_5valuefMu_ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (__macro_local_5valuefMu_: Int) in
                                __macro_local_5valuefMu_
                            },
                            (
                                (.value, .decode(Int.self)),
                            ),
                        )
                    }
                    self.value = __macro_local_5valuefMu_
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `existing initializer is not replaced`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Foo {
            let value: Int

            init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(FormaDecoder::DecodingError) {
                self.value = 0
            }
        }
        """,
        expandedSource: """
            struct Foo {
                let value: Int

                init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(FormaDecoder::DecodingError) {
                    self.value = 0
                }
            }

            extension Foo: FormaDecoder::Decodable {
                private enum CodingKeys: String, CodingKey {
                    case value
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `public structure gets a public initializer`() {
    assertMacroExpansion(
        """
        @Decodable
        public struct Foo {
            public let value: Int
        }
        """,
        expandedSource: """
            public struct Foo {
                public let value: Int
            }

            extension Foo: FormaDecoder::Decodable {
                public init(
                    from decoder: inout some FormaDecoder::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(FormaDecoder::DecodingError) {
                    let __macro_local_5valuefMu_ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (__macro_local_5valuefMu_: Int) in
                                __macro_local_5valuefMu_
                            },
                            (
                                (.value, .decode(Int.self)),
                            ),
                        )
                    }
                    self.value = __macro_local_5valuefMu_
                }

                private enum CodingKeys: String, CodingKey {
                    case value
                }
            }
            """,
        macros: macros,
    )
}

// MARK: - Diagnostics

@Test
private func `non-decodable element types are rejected`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Foo {
            var value: [() -> Void]
        }
        """,
        expandedSource: """
            struct Foo {
                var value: [() -> Void]
            }

            extension Foo: FormaDecoder::Decodable {
                init(
                    from decoder: inout some FormaDecoder::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(FormaDecoder::DecodingError) {
                }

                private enum CodingKeys: CodingKey {
                }
            }
            """,
        diagnostics: [
            DiagnosticSpec(
                message: "Property 'value' contains a type that cannot conform to Decodable: '() -> Void'.",
                line: 3,
                column: 17,
            )
        ],
        macros: macros,
    )
}

@Test
private func `properties without a type annotation infer their type`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Foo {
            var value = 10
        }
        """,
        expandedSource: """
            struct Foo {
                var value = 10
            }

            extension Foo: FormaDecoder::Decodable {
                init(
                    from decoder: inout some FormaDecoder::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(FormaDecoder::DecodingError) {
                    let __macro_local_5valuefMu_ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (__macro_local_5valuefMu_: _$FieldWitness._$value) in
                                __macro_local_5valuefMu_
                            },
                            (
                                (.value, .decode(_$FieldWitness._$value.self)),
                            ),
                        )
                    }
                    self.value = __macro_local_5valuefMu_
                }

                private enum CodingKeys: String, CodingKey {
                    case value
                }

                private protocol _$FieldTypes {
                    associatedtype _$value
                    static var _$valueDefault: _$value {
                        get
                    }
                }

                private enum _$FieldWitness: _$FieldTypes {
                    static let _$valueDefault = 10
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `non-struct declarations are rejected`() {
    assertMacroExpansion(
        """
        @Decodable
        enum Foo {
            case value
        }
        """,
        expandedSource: """
            enum Foo {
                case value
            }
            """,
        diagnostics: [
            DiagnosticSpec(
                message: "@Decodable can only be applied to a structure.",
                line: 1,
                column: 1,
            )
        ],
        macros: macros,
    )
}
