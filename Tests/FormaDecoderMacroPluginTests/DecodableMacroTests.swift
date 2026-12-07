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
                    _ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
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
                            at: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.value.stringValue)]),
                            debugDescription: "Expected a value for key \\(CodingKeys.value.stringValue), but the key was not found.",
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
                        case .id:
                            _storage._$id = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, Int.self, context: &context)
                        case .name:
                            _storage._$name = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, String.self, context: &context)
                        }
                    }
                    _ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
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
                        throw FormaDecoder::DecodingError.dataCorrupted(
                            at: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.id.stringValue)]),
                            debugDescription: "Expected a value for key \\(CodingKeys.id.stringValue), but the key was not found.",
                        )
                    }
                    self.id = _$id
                    guard let _$name = _storage._$name else {
                        throw FormaDecoder::DecodingError.dataCorrupted(
                            at: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.name.stringValue)]),
                            debugDescription: "Expected a value for key \\(CodingKeys.name.stringValue), but the key was not found.",
                        )
                    }
                    self.name = _$name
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
                        case .observed:
                            _storage._$observed = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, Int.self, context: &context)
                        }
                    }
                    _ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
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
                            at: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.value.stringValue)]),
                            debugDescription: "Expected a value for key \\(CodingKeys.value.stringValue), but the key was not found.",
                        )
                    }
                    self.value = _$value
                    guard let _$observed = _storage._$observed else {
                        throw FormaDecoder::DecodingError.dataCorrupted(
                            at: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.observed.stringValue)]),
                            debugDescription: "Expected a value for key \\(CodingKeys.observed.stringValue), but the key was not found.",
                        )
                    }
                    self.observed = _$observed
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
                    _ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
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
                            at: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.value.stringValue)]),
                            debugDescription: "Expected a value for key \\(CodingKeys.value.stringValue), but the key was not found.",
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
                    _ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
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
                            at: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.value.stringValue)]),
                            debugDescription: "Expected a value for key \\(CodingKeys.value.stringValue), but the key was not found.",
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
                            _storage._$value = try Self.__macro_local_15PropertyStoragefMu_Helpers.decode(&decoder, _$FieldWitness._$value.self, context: &context)
                        }
                    }
                    _ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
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
                        throw FormaDecoder::DecodingError.dataCorrupted(
                            at: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.value.stringValue)]),
                            debugDescription: "Expected a value for key \\(CodingKeys.value.stringValue), but the key was not found.",
                        )
                    }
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
