import SwiftDiagnostics
import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import SwiftSyntaxMacrosGenericTestSupport
import Testing
@testable import FormaMacroPlugin

private let macros: [String: any Macro.Type] = [
    "Encodable": EncodableMacro.self
]

// MARK: - Expansion

@Test
private func `single stored property`() {
    assertMacroExpansion(
        """
        @Encodable
        struct Foo {
            let value: Int
        }
        """,
        expandedSource: """
            struct Foo {
                let value: Int
            }

            extension Foo: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .value, value: .encode(self.value)))
                    }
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
        @Encodable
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

            extension Foo: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(
                            with: &context,
                            (
                                (key: .id, value: .encode(self.id)),
                                (key: .name, value: .encode(self.name)),
                            ),
                        )
                    }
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
private func `snake cased coding keys`() {
    assertMacroExpansion(
        """
        @Encodable(keyStrategy: .snakecased)
        struct Foo {
            let userName: String
        }
        """,
        expandedSource: """
            struct Foo {
                let userName: String
            }

            extension Foo: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .userName, value: .encode(self.userName)))
                    }
                }

                private enum CodingKeys: String, CodingKey {
                    case userName = "user_name"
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
        @Encodable
        struct Empty {}
        """,
        expandedSource: """
            struct Empty {}

            extension Empty: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(
                            with: &context,
                            (
                            ),
                        )
                    }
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
        @Encodable
        struct Foo {
            var value: Int
            var computed: Int {
                value * 2
            }
            static let shared = 0
        }
        """,
        expandedSource: """
            struct Foo {
                var value: Int
                var computed: Int {
                    value * 2
                }
                static let shared = 0
            }

            extension Foo: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .value, value: .encode(self.value)))
                    }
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
private func `existing CodingKeys is reused`() {
    assertMacroExpansion(
        """
        @Encodable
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

            extension Foo: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .value, value: .encode(self.value)))
                    }
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `existing encoding function is not replaced`() {
    assertMacroExpansion(
        """
        @Encodable
        struct Foo {
            let value: Int

            func encode(to encoder: inout some Encoder & ~Escapable, with context: inout Void) throws(Forma::EncodingError) {
            }
        }
        """,
        expandedSource: """
            struct Foo {
                let value: Int

                func encode(to encoder: inout some Encoder & ~Escapable, with context: inout Void) throws(Forma::EncodingError) {
                }
            }

            extension Foo: Forma::Encodable {
                private enum CodingKeys: String, CodingKey {
                    case value
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `public structure gets a public encoding function`() {
    assertMacroExpansion(
        """
        @Encodable
        public struct Foo {
            public let value: Int
        }
        """,
        expandedSource: """
            public struct Foo {
                public let value: Int
            }

            extension Foo: Forma::Encodable {
                public func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .value, value: .encode(self.value)))
                    }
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
private func `properties without a type annotation are encoded`() {
    assertMacroExpansion(
        """
        @Encodable
        struct Foo {
            var value = 10
        }
        """,
        expandedSource: """
            struct Foo {
                var value = 10
            }

            extension Foo: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .value, value: .encode(self.value)))
                    }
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
private func `CodingKeys is not generated when Decodable is attached`() {
    assertMacroExpansion(
        """
        @Decodable
        @Encodable
        struct Foo {
            let value: Int
        }
        """,
        expandedSource: """
            @Decodable
            struct Foo {
                let value: Int
            }

            extension Foo: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .value, value: .encode(self.value)))
                    }
                }
            }
            """,
        diagnostics: [
            DiagnosticSpec(
                message: "@Decodable and @Encodable are both applied; use @Codable instead.",
                line: 2,
                column: 1,
                severity: .warning,
            )
        ],
        macros: macros,
    )
}

// MARK: - Diagnostics

@Test
private func `non-encodable element types are rejected`() {
    assertMacroExpansion(
        """
        @Encodable
        struct Foo {
            var value: [() -> Void]
        }
        """,
        expandedSource: """
            struct Foo {
                var value: [() -> Void]
            }

            extension Foo: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(
                            with: &context,
                            (
                            ),
                        )
                    }
                }

                private enum CodingKeys: CodingKey {
                }
            }
            """,
        diagnostics: [
            DiagnosticSpec(
                message: "Property 'value' contains a type that cannot conform to Encodable: '() -> Void'.",
                line: 3,
                column: 17,
            )
        ],
        macros: macros,
    )
}

@Test
private func `non-struct declarations are rejected`() {
    assertMacroExpansion(
        """
        @Encodable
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
                message: "@Encodable can only be applied to a structure.",
                line: 1,
                column: 1,
            )
        ],
        macros: macros,
    )
}
