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
                    var _$value: Int? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .value:
                            _$value = try container.decodeField(field, as: Int.self, with: &context)
                        case nil:
                            try container.skipField(field)
                        }
                    }
                    self.value = try _$value.orDataCorrupted(codingPath: container.codingPath(appending: .value))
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
