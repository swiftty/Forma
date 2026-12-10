import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import SwiftSyntaxMacrosGenericTestSupport
import Testing
@testable import FormaDecoderMacroPlugin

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

            extension Foo: FormaDecoder::Decodable {
                init(
                    from decoder: inout some FormaDecoder::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(FormaDecoder::DecodingError) {
                    var _storage = __macro_local_15PropertyStoragefMu_()
                    let _propertyDecoder = FormaDecoder::ContainerValueDecoder<Void, DecodingContext>.decode {
                        decoder, context throws(FormaDecoder::DecodingError) in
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
                    _ = try decoder.container(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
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
                        throw FormaDecoder::DecodingError.dataCorrupted(
                            .init(
                                codingPath: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.value.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.value.stringValue), but the key was not found.",
                            )
                        )
                    }
                    self.value = _$value
                }

                private enum __macro_local_15PropertyStoragefMu_Helpers {
                    static func decode<T: FormaDecoder::Decodable, Context: ~Copyable & ~Escapable>(
                        _ decoder: inout any FormaDecoder::Decoder & ~Escapable,
                        _ type: T.Type,
                        context: inout Context
                    ) throws(FormaDecoder::DecodingError) -> T where T.DecodingContext == Context {
                        try decoder.decode(T.self, with: &context)
                    }
                    @_disfavoredOverload
                    static func decode<T: FormaDecoder::Decodable, Context: ~Copyable & ~Escapable>(
                        _ decoder: inout any FormaDecoder::Decoder & ~Escapable,
                        _ type: T.Type,
                        context: inout Context
                    ) throws(FormaDecoder::DecodingError) -> T where T.DecodingContext == Void {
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

            extension Foo: FormaDecoder::Encodable {
                func encode(
                    to encoder: inout some FormaDecoder::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(FormaDecoder::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(FormaDecoder::EncodingError) in
                        try container.encode(with: &context, (key: .value, value: .encode(self.value)))
                    }
                }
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
                message: "@Codable can only be applied to a structure.",
                line: 1,
                column: 1,
            )
        ],
        macros: macros,
    )
}
