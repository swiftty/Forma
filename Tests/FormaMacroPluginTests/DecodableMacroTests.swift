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
                        case .id:
                            _storage._$id = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, Int.self, context: &context)
                        case .name:
                            _storage._$name = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, String.self, context: &context)
                        }
                    }
                    _ = try decoder.container(keyedBy: CodingKeys.self) { container throws(Forma::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (_: Void) in
                                ()
                            },
                            (
                                (.id, _propertyDecoder),
                            ),
                        )
                    }
                    guard let _$id = _storage._$id else {
                        throw Forma::DecodingError.dataCorrupted(
                            .init(
                                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.id.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.id.stringValue), but the key was not found.",
                            )
                        )
                    }
                    self.id = _$id
                    guard let _$name = _storage._$name else {
                        throw Forma::DecodingError.dataCorrupted(
                            .init(
                                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.name.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.name.stringValue), but the key was not found.",
                            )
                        )
                    }
                    self.name = _$name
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
                    var _$id: Int?
                    var _$name: String?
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
                        case .userName:
                            _storage._$userName = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, String.self, context: &context)
                        }
                    }
                    _ = try decoder.container(keyedBy: CodingKeys.self) { container throws(Forma::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (_: Void) in
                                ()
                            },
                            (
                                (.userName, _propertyDecoder),
                            ),
                        )
                    }
                    guard let _$userName = _storage._$userName else {
                        throw Forma::DecodingError.dataCorrupted(
                            .init(
                                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.userName.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.userName.stringValue), but the key was not found.",
                            )
                        )
                    }
                    self.userName = _$userName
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
                    var _$userName: String?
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
                        case .child:
                            _storage._$child = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, Child.self, context: &context)
                        }
                    }
                    _ = try decoder.container(keyedBy: CodingKeys.self) { container throws(Forma::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (_: Void) in
                                ()
                            },
                            (
                                (.child, _propertyDecoder),
                            ),
                        )
                    }
                    guard let _$child = _storage._$child else {
                        throw Forma::DecodingError.dataCorrupted(
                            .init(
                                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.child.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.child.stringValue), but the key was not found.",
                            )
                        )
                    }
                    self.child = _$child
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
                    var _$child: Child?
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
                    var _storage = __macro_local_15PropertyStoragefMu0_()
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
                            _storage._$value = try Self.__macro_local_15PropertyStoragefMu0_Helpers.decode(&decoder, _$valueType.self, context: &context)
                        case .infered:
                            _storage._$infered = try Self.__macro_local_15PropertyStoragefMu0_Helpers.decode(&decoder, _$FieldWitness._$infered.self, context: &context)
                        case .other:
                            _storage._$other = try Self.__macro_local_15PropertyStoragefMu0_Helpers.decode(&decoder, _$otherType.self, context: &context)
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
                    if let _$infered = _storage._$infered {
                        self.infered = _$infered
                    } else if let _$infered = (Swift.Optional<Any>.none as Any) as? _$FieldWitness._$infered {
                        self.infered = _$infered
                    } else {
                        throw Forma::DecodingError.dataCorrupted(
                            .init(
                                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.infered.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.infered.stringValue), but the key was not found.",
                            )
                        )
                    }
                    guard let _$other = _storage._$other else {
                        throw Forma::DecodingError.dataCorrupted(
                            .init(
                                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.other.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.other.stringValue), but the key was not found.",
                            )
                        )
                    }
                    self.other = _$other
                }

                private enum __macro_local_15PropertyStoragefMu0_Helpers {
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

                private struct __macro_local_15PropertyStoragefMu0_ {
                    var _$value: _$valueType?
                    var _$infered: _$FieldWitness._$infered?
                    var _$other: _$otherType?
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
                    var _storage = __macro_local_15PropertyStoragefMu1_()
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
                            _storage._$value = try Self.__macro_local_15PropertyStoragefMu1_Helpers.decode(&decoder, _$valueType.self, context: &context)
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

                private enum __macro_local_15PropertyStoragefMu1_Helpers {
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

                private struct __macro_local_15PropertyStoragefMu1_ {
                    var _$value: _$valueType?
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
                        case .observed:
                            _storage._$observed = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, Int.self, context: &context)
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
                    guard let _$observed = _storage._$observed else {
                        throw Forma::DecodingError.dataCorrupted(
                            .init(
                                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.observed.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.observed.stringValue), but the key was not found.",
                            )
                        )
                    }
                    self.observed = _$observed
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
                    var _$observed: Int?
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

                @usableFromInline enum __macro_local_15PropertyStoragefMu_Helpers {
                    @usableFromInline
                    static func decode<T: Forma::Decodable, Context: ~Copyable & ~Escapable>(
                        _ decoder: inout any Forma::Decoder & ~Escapable,
                        _ type: T.Type,
                        context: inout Context
                    ) throws(Forma::DecodingError) -> T where T.DecodingContext == Context {
                        try decoder.decode(T.self, with: &context)
                    }
                    @usableFromInline
                    @_disfavoredOverload
                    static func decode<T: Forma::Decodable, Context: ~Copyable & ~Escapable>(
                        _ decoder: inout any Forma::Decoder & ~Escapable,
                        _ type: T.Type,
                        context: inout Context
                    ) throws(Forma::DecodingError) -> T where T.DecodingContext == Void {
                        try decoder.decode(T.self)
                    }
                }

                @usableFromInline struct __macro_local_15PropertyStoragefMu_ {
                    @usableFromInline
                    var _$value: Int?
                    @usableFromInline
                    init() {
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
                            _storage._$value = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, _$FieldWitness._$value.self, context: &context)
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
                    if let _$value = _storage._$value {
                        self.value = _$value
                    } else if let _$value = (Swift.Optional<Any>.none as Any) as? _$FieldWitness._$value {
                        self.value = _$value
                    } else {
                        throw Forma::DecodingError.dataCorrupted(
                            .init(
                                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.value.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.value.stringValue), but the key was not found.",
                            )
                        )
                    }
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
                    var _$value: _$FieldWitness._$value?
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
                            _storage._$value = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, _$FieldWitness._$value.self, context: &context)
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
                    if let _$value = _storage._$value {
                        self.value = _$value
                    } else if let _$value = (Swift.Optional<Any>.none as Any) as? _$FieldWitness._$value {
                        self.value = _$value
                    } else {
                        throw Forma::DecodingError.dataCorrupted(
                            .init(
                                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.value.stringValue)]),
                                debugDescription: "Expected a value for key \\(CodingKeys.value.stringValue), but the key was not found.",
                            )
                        )
                    }
                }

                @usableFromInline enum __macro_local_15PropertyStoragefMu_Helpers {
                    @usableFromInline
                    static func decode<T: Forma::Decodable, Context: ~Copyable & ~Escapable>(
                        _ decoder: inout any Forma::Decoder & ~Escapable,
                        _ type: T.Type,
                        context: inout Context
                    ) throws(Forma::DecodingError) -> T where T.DecodingContext == Context {
                        try decoder.decode(T.self, with: &context)
                    }
                    @usableFromInline
                    @_disfavoredOverload
                    static func decode<T: Forma::Decodable, Context: ~Copyable & ~Escapable>(
                        _ decoder: inout any Forma::Decoder & ~Escapable,
                        _ type: T.Type,
                        context: inout Context
                    ) throws(Forma::DecodingError) -> T where T.DecodingContext == Void {
                        try decoder.decode(T.self)
                    }
                }

                @usableFromInline struct __macro_local_15PropertyStoragefMu_ {
                    @usableFromInline
                    var _$value: _$FieldWitness._$value?
                    @usableFromInline
                    init() {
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
                        case .items:
                            _storage._$items = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, Deferred<[Int]?>.self, context: &context)
                        }
                    }
                    _ = try decoder.container(keyedBy: CodingKeys.self) { container throws(Forma::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (_: Void) in
                                ()
                            },
                            (
                                (.items, _propertyDecoder),
                            ),
                        )
                    }
                    self._items = _storage._$items ?? Deferred<[Int]?>.resolvedNil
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
                    var _$items: Deferred<[Int]?>?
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
                        case .items:
                            _storage._$items = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, Forma::Deferred<[Int]?>.self, context: &context)
                        }
                    }
                    _ = try decoder.container(keyedBy: CodingKeys.self) { container throws(Forma::DecodingError) in
                        try container.decode(
                            with: &context,
                            to: { (_: Void) in
                                ()
                            },
                            (
                                (.items, _propertyDecoder),
                            ),
                        )
                    }
                    self._items = _storage._$items ?? Forma::Deferred<[Int]?>.resolvedNil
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
                    var _$items: Forma::Deferred<[Int]?>?
                }

                private enum CodingKeys: String, CodingKey {
                    case items
                }
            }
            """,
        macros: macros,
    )
}
