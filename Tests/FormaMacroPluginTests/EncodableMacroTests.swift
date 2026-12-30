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
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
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
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .id, value: .encode(self.id)))
                        try container.encode(with: &context, (key: .name, value: .encode(self.name)))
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
private func `many stored properties are encoded one at a time`() {
    assertMacroExpansion(
        """
        @Encodable
        struct Foo {
            let p1: Int
            let p2: Int
            let p3: Int
            let p4: Int
            let p5: Int
            let p6: Int
            let p7: Int
            let p8: Int
            let p9: Int
        }
        """,
        expandedSource: """
            struct Foo {
                let p1: Int
                let p2: Int
                let p3: Int
                let p4: Int
                let p5: Int
                let p6: Int
                let p7: Int
                let p8: Int
                let p9: Int
            }

            extension Foo: Forma::Encodable {
                func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .p1, value: .encode(self.p1)))
                        try container.encode(with: &context, (key: .p2, value: .encode(self.p2)))
                        try container.encode(with: &context, (key: .p3, value: .encode(self.p3)))
                        try container.encode(with: &context, (key: .p4, value: .encode(self.p4)))
                        try container.encode(with: &context, (key: .p5, value: .encode(self.p5)))
                        try container.encode(with: &context, (key: .p6, value: .encode(self.p6)))
                        try container.encode(with: &context, (key: .p7, value: .encode(self.p7)))
                        try container.encode(with: &context, (key: .p8, value: .encode(self.p8)))
                        try container.encode(with: &context, (key: .p9, value: .encode(self.p9)))
                    }
                }

                private enum CodingKeys: String, CodingKey {
                    case p1
                    case p2
                    case p3
                    case p4
                    case p5
                    case p6
                    case p7
                    case p8
                    case p9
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
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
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
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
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
private func `raw representable enum`() {
    assertMacroExpansion(
        """
        @Encodable
        enum Foo: Int {
            case a
            case b
        }
        """,
        expandedSource: """
            enum Foo: Int {
                case a
                case b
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
        @Encodable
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

            extension Foo: Forma::Encodable {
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
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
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
                @inlinable public func encode(
                    to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
                    with context: inout EncodingContext
                ) throws(Forma::EncodingError) {
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                        try container.encode(with: &context, (key: .value, value: .encode(self.value)))
                    }
                }

                @usableFromInline enum CodingKeys: String, CodingKey {
                    case value

                    @usableFromInline
                    init?(stringValue: String) {
                        self.init(rawValue: stringValue)
                    }

                    @usableFromInline
                    init?(intValue: Int) {
                        self.init(stringValue: "\\(intValue)")
                    }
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
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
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
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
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
                    try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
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
                message: "@Encodable can only be applied to a structure or a RawRepresentable type.",
                line: 1,
                column: 1,
            )
        ],
        macros: macros,
    )
}
