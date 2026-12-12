import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import SwiftSyntaxMacrosGenericTestSupport
import Testing
@testable import FormaMacroPlugin

private let macros: [String: any Macro.Type] = [
    "Codable": CodableMacro.self
]

// MARK: - Expansion

@Test
private func `single stored property`() {
    assertMacroExpansion(
        """
        @Codable
        struct Foo {
            let value: Int
        }
        """,
        expandedSource: """
            struct Foo {
                let value: Int
            }

            extension Foo: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _storage = __macro_local_15PropertyStoragefMu_()
                    let _propertyDecoder = Forma::ContainerValueDecoder<Void, DecodingContext>.decode {
                        decoder, context throws(Forma::DecodingError) in
                        let key: CodingKeys?
                        switch decoder.codingPath.components.last {
                        case .some(.stringKey(let value)):
                            key = CodingKeys(stringValue: value)
                        case .some(.intKey(let value)):
                            key = CodingKeys(intValue: value)
                        case .some(.index), .none:
                            key = nil
                        }
                        guard let key else {
                            return
                        }
                        switch key {
                        case .value:
                            _storage._$value = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, Int.self, context: &context)
                        }
                    }
                    _ = try decoder.container(keyedBy: CodingKeys.self) { container throws(Forma::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (_: Void) in
                                ()
                            },
                            (
                                (.value, _propertyDecoder),
                            ),
                        )
                    }
                    guard let _$value = _storage._$value else {
                        throw Forma::DecodingError.dataCorrupted(
                            .init(
                                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.value.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.value.stringValue), but the key was not found.",
                            )
                        )
                    }
                    self.value = _$value
                }

                private enum __macro_local_15PropertyStoragefMu_Helpers {
                    static func decode<T: Forma::Decodable, Context: ~Copyable & ~Escapable>(
                        _ decoder: inout any Forma::Decoder & ~Escapable,
                        _ type: T.Type,
                        context: inout Context
                    ) throws(Forma::DecodingError) -> T where T.DecodingContext == Context {
                        try decoder.decode(T.self, with: &context)
                    }
                    @_disfavoredOverload
                    static func decode<T: Forma::Decodable, Context: ~Copyable & ~Escapable>(
                        _ decoder: inout any Forma::Decoder & ~Escapable,
                        _ type: T.Type,
                        context: inout Context
                    ) throws(Forma::DecodingError) -> T where T.DecodingContext == Void {
                        try decoder.decode(T.self)
                    }
                }

                private struct __macro_local_15PropertyStoragefMu_ {
                    var _$value: Int?
                }

                private enum CodingKeys: String, CodingKey {
                    case value
                }
            }

            extension Foo: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .value, value: .encode(self.value)))
                    }
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `raw representable enum`() {
    assertMacroExpansion(
        """
        @Codable
        enum Foo: String {
            case a
            case b
        }
        """,
        expandedSource: """
            enum Foo: String {
                case a
                case b
            }

            extension Foo: Forma::Decodable {
            }

            extension Foo: Forma::Encodable {
            }
            """,
        macros: macros,
    )
}

@Test
private func `raw representable structure`() {
    assertMacroExpansion(
        """
        @Codable
        struct Foo: RawRepresentable {
            let rawValue: Int

            init?(rawValue: Int) {
                self.rawValue = rawValue
            }
        }
        """,
        expandedSource: """
            struct Foo: RawRepresentable {
                let rawValue: Int

                init?(rawValue: Int) {
                    self.rawValue = rawValue
                }
            }

            extension Foo: Forma::Decodable {
            }

            extension Foo: Forma::Encodable {
            }
            """,
        macros: macros,
    )
}

// MARK: - Diagnostics

@Test
private func `non-struct declarations are rejected`() {
    assertMacroExpansion(
        """
        @Codable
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
                message: "@Codable can only be applied to a structure or a RawRepresentable type.",
                line: 1,
                column: 1,
            )
        ],
        macros: macros,
    )
}
