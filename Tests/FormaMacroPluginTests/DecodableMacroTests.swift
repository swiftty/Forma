import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import SwiftSyntaxMacrosGenericTestSupport
import Testing
@testable import FormaMacroPlugin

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

            extension Foo: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _$id: Int? = nil
                    var _$name: String? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .id:
                            _$id = try container.decodeField(field, as: Int.self, with: &context)
                        case .name:
                            _$name = try container.decodeField(field, as: String.self, with: &context)
                        case nil:
                            try container.skipField(field)
                        }
                    }
                    self.id = try _$id.orDataCorrupted(codingPath: container.codingPath(appending: .id))
                    self.name = try _$name.orDataCorrupted(codingPath: container.codingPath(appending: .name))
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
        @Decodable(keyStrategy: .snakecased)
        struct Foo {
            let userName: String
        }
        """,
        expandedSource: """
            struct Foo {
                let userName: String
            }

            extension Foo: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _$userName: String? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .userName:
                            _$userName = try container.decodeField(field, as: String.self, with: &context)
                        case nil:
                            try container.skipField(field)
                        }
                    }
                    self.userName = try _$userName.orDataCorrupted(codingPath: container.codingPath(appending: .userName))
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
        @Decodable
        struct Empty {}
        """,
        expandedSource: """
            struct Empty {}

            extension Empty: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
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
        @Decodable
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
            """,
        macros: macros,
    )
}

@Test
private func `raw representable enum with an explicit conformance`() {
    assertMacroExpansion(
        """
        @Decodable
        enum Foo: RawRepresentable {
            case a
        }
        """,
        expandedSource: """
            enum Foo: RawRepresentable {
                case a
            }

            extension Foo: Forma::Decodable {
            }
            """,
        macros: macros,
    )
}

@Test
private func `raw representable enum with a Swift qualified conformance`() {
    assertMacroExpansion(
        """
        @Decodable
        enum Foo: Swift::RawRepresentable {
            case a
        }
        """,
        expandedSource: """
            enum Foo: Swift::RawRepresentable {
                case a
            }

            extension Foo: Forma::Decodable {
            }
            """,
        macros: macros,
    )
}

@Test
private func `raw value type qualified with Swift`() {
    assertMacroExpansion(
        """
        @Decodable
        enum Foo: Swift::String {
            case a
        }
        """,
        expandedSource: """
            enum Foo: Swift::String {
                case a
            }

            extension Foo: Forma::Decodable {
            }
            """,
        macros: macros,
    )
}

@Test
private func `enum declaring raw value requirements`() {
    assertMacroExpansion(
        """
        @Decodable
        enum Foo {
            case a

            var rawValue: String {
                "a"
            }

            init?(rawValue: String) {
                self = .a
            }
        }
        """,
        expandedSource: """
            enum Foo {
                case a

                var rawValue: String {
                    "a"
                }

                init?(rawValue: String) {
                    self = .a
                }
            }

            extension Foo: Forma::Decodable {
            }
            """,
        macros: macros,
    )
}

@Test
private func `raw representable structure`() {
    assertMacroExpansion(
        """
        @Decodable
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
            """,
        macros: macros,
    )
}

@Test
private func `nested structure`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Parent {
            var child: Child
        }

        extension Parent {
            @Decodable
            struct Child {
                var value: Int
                var infered = "Hello"
                var other: Other
            }

            @Decodable
            struct Other {
                var value: Float
            }
        }
        """,
        expandedSource: """
            struct Parent {
                var child: Child
            }

            extension Parent {
                struct Child {
                    var value: Int
                    var infered = "Hello"
                    var other: Other

                    private typealias _$valueType = Int

                    private typealias _$otherType = Other
                }
                struct Other {
                    var value: Float

                    private typealias _$valueType = Float
                }
            }

            extension Parent: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _$child: Child? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .child:
                            _$child = try container.decodeField(field, as: Child.self, with: &context)
                        case nil:
                            try container.skipField(field)
                        }
                    }
                    self.child = try _$child.orDataCorrupted(codingPath: container.codingPath(appending: .child))
                }

                private enum CodingKeys: String, CodingKey {
                    case child
                }
            }

            extension Parent.Child: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _$value: _$valueType? = nil
                    var _$infered: _$FieldWitness._$infered? = nil
                    var _$other: _$otherType? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .value:
                            _$value = try container.decodeField(field, as: _$valueType.self, with: &context)
                        case .infered:
                            _$infered = try container.decodeField(field, as: _$FieldWitness._$infered.self, with: &context)
                        case .other:
                            _$other = try container.decodeField(field, as: _$otherType.self, with: &context)
                        case nil:
                            try container.skipField(field)
                        }
                    }
                    self.value = try _$value.orDataCorrupted(codingPath: container.codingPath(appending: .value))
                    self.infered = try _$infered.orDataCorrupted(codingPath: container.codingPath(appending: .infered))
                    self.other = try _$other.orDataCorrupted(codingPath: container.codingPath(appending: .other))
                }

                private enum CodingKeys: String, CodingKey {
                    case value
                    case infered
                    case other
                }

                private protocol _$FieldTypes {
                    associatedtype _$infered
                    static var _$inferedDefault: _$infered {
                        get
                    }
                }

                private enum _$FieldWitness: _$FieldTypes {
                    static let _$inferedDefault = "Hello"
                }
            }

            extension Parent.Other: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _$value: _$valueType? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .value:
                            _$value = try container.decodeField(field, as: _$valueType.self, with: &context)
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

            extension Foo: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _$value: Int? = nil
                    var _$observed: Int? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .value:
                            _$value = try container.decodeField(field, as: Int.self, with: &context)
                        case .observed:
                            _$observed = try container.decodeField(field, as: Int.self, with: &context)
                        case nil:
                            try container.skipField(field)
                        }
                    }
                    self.value = try _$value.orDataCorrupted(codingPath: container.codingPath(appending: .value))
                    self.observed = try _$observed.orDataCorrupted(codingPath: container.codingPath(appending: .observed))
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

            init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(Forma::DecodingError) {
                self.value = 0
            }
        }
        """,
        expandedSource: """
            struct Foo {
                let value: Int

                init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(Forma::DecodingError) {
                    self.value = 0
                }
            }

            extension Foo: Forma::Decodable {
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

            extension Foo: Forma::Decodable {
                @inlinable public init(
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

            extension Foo: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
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

            extension Foo: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _$value: _$FieldWitness._$value? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .value:
                            _$value = try container.decodeField(field, as: _$FieldWitness._$value.self, with: &context)
                        case nil:
                            try container.skipField(field)
                        }
                    }
                    self.value = try _$value.orDataCorrupted(codingPath: container.codingPath(appending: .value))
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
private func `public structure with inferred types uses usableFromInline helpers`() {
    assertMacroExpansion(
        """
        @Decodable
        public struct Foo {
            public var value = 10
        }
        """,
        expandedSource: """
            public struct Foo {
                public var value = 10
            }

            extension Foo: Forma::Decodable {
                @inlinable public init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _$value: _$FieldWitness._$value? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .value:
                            _$value = try container.decodeField(field, as: _$FieldWitness._$value.self, with: &context)
                        case nil:
                            try container.skipField(field)
                        }
                    }
                    self.value = try _$value.orDataCorrupted(codingPath: container.codingPath(appending: .value))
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

                @usableFromInline protocol _$FieldTypes {
                    associatedtype _$value
                    static var _$valueDefault: _$value {
                        get
                    }
                }

                @usableFromInline enum _$FieldWitness: _$FieldTypes {
                    @usableFromInline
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
                message: "@Decodable can only be applied to a structure or a RawRepresentable type.",
                line: 1,
                column: 1,
            )
        ],
        macros: macros,
    )
}

@Test
private func `deferred property wrapper decodes the backing storage`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Foo {
            @Deferred var items: [Int]?
        }
        """,
        expandedSource: """
            struct Foo {
                @Deferred var items: [Int]?
            }

            extension Foo: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _$items: Deferred<[Int]?>? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .items:
                            _$items = try container.decodeField(field, as: Deferred<[Int]?>.self, with: &context)
                        case nil:
                            try container.skipField(field)
                        }
                    }
                    self._items = _$items ?? Deferred<[Int]?>.resolvedNil
                }

                private enum CodingKeys: String, CodingKey {
                    case items
                }
            }
            """,
        macros: macros,
    )
}

@Test
private func `module qualified deferred property wrapper decodes the backing storage`() {
    assertMacroExpansion(
        """
        @Decodable
        struct Foo {
            @Forma::Deferred var items: [Int]?
        }
        """,
        expandedSource: """
            struct Foo {
                @Forma::Deferred var items: [Int]?
            }

            extension Foo: Forma::Decodable {
                init(
                    from decoder: inout some Forma::Decoder & ~Escapable,
                    context: inout DecodingContext
                ) throws(Forma::DecodingError) {
                    var _$items: Forma::Deferred<[Int]?>? = nil
                    var container = try decoder.container(keyedBy: CodingKeys.self)
                    while let field = try container.nextField() {
                        switch field.key {
                        case .items:
                            _$items = try container.decodeField(field, as: Forma::Deferred<[Int]?>.self, with: &context)
                        case nil:
                            try container.skipField(field)
                        }
                    }
                    self._items = _$items ?? Forma::Deferred<[Int]?>.resolvedNil
                }

                private enum CodingKeys: String, CodingKey {
                    case items
                }
            }
            """,
        macros: macros,
    )
}
