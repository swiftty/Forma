import Foundation

public struct ContainerValueDecoder<Out: ~Copyable, Context: ~Copyable & ~Escapable> {
    @usableFromInline
    let _decode: (inout any Decoder & ~Escapable, inout Context) throws(DecodingError) -> Out

    /// A JSON-specific variant of ``_decode`` that avoids boxing the parser in
    /// an existential for the common macro-generated decoders.
    @usableFromInline
    let _decodeJSON: (inout JSONParser, inout Context) throws(DecodingError) -> Out

    @usableFromInline
    init(
        _decode: @escaping (inout any Decoder & ~Escapable, inout Context) throws(DecodingError) -> Out,
        decodeJSON: @escaping (inout JSONParser, inout Context) throws(DecodingError) -> Out,
    ) {
        self._decode = _decode
        self._decodeJSON = decodeJSON
    }

    /// Creates a decoder that only knows how to decode through an existential.
    ///
    /// Used for user-provided custom decoding bodies; the JSON path falls back
    /// to calling the existential-based closure.
    @usableFromInline
    init(_decode: @escaping (inout any Decoder & ~Escapable, inout Context) throws(DecodingError) -> Out) {
        self._decode = _decode
        self._decodeJSON = { decoder, context throws(DecodingError) in
            try decoder.withAnyDecoder { anyDecoder throws(DecodingError) in
                try _decode(&anyDecoder, &context)
            }
        }
    }

    /// Creates a JSON-only decoder used by typed containers to erase property
    /// decoders without also paying for an existential-based closure.
    ///
    /// The decoder must never be called through the existential path.
    @usableFromInline
    init(decodeJSON: @escaping (inout JSONParser, inout Context) throws(DecodingError) -> Out) {
        self._decode = { _, _ throws(DecodingError) in
            preconditionFailure("JSON-only container decoder used through an existential decoder")
        }
        self._decodeJSON = decodeJSON
    }

    @usableFromInline
    func callAsFunction(
        _ decoder: inout any Decoder & ~Escapable,
        with context: inout Context,
    ) throws(DecodingError) -> Out {
        return try _decode(&decoder, &context)
    }
}

extension ContainerValueDecoder where Context: ~Copyable & ~Escapable {
    @usableFromInline
    func callAsFunction(
        _ decoder: inout JSONParser,
        with context: inout Context,
    ) throws(DecodingError) -> Out {
        return try _decodeJSON(&decoder, &context)
    }
}

extension ContainerValueDecoder where Context == Void {

    @inlinable
    @inline(always)
    public static func decode(
        _ body: @escaping (inout any Decoder & ~Escapable) throws(DecodingError) -> Out
    ) -> ContainerValueDecoder<Out, Context> {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try body(&decoder)
            },
            decodeJSON: { decoder, _ throws(DecodingError) in
                try decoder.withAnyDecoder { anyDecoder throws(DecodingError) in
                    try body(&anyDecoder)
                }
            },
        )
    }

    @inlinable
    @inline(always)
    public static func decode<Element>(_ type: [Element].Type) -> ContainerValueDecoder<[Element], Context>
    where Element: Decodable, Element.DecodingContext == Void {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.decode([Element].self)
            },
            decodeJSON: { decoder, _ throws(DecodingError) in
                try decoder.decode([Element].self)
            },
        )
    }

    @inlinable
    @inline(always)
    public static func decode<let size: Int, Element>(
        _ type: InlineArray<size, Element>.Type
    ) -> ContainerValueDecoder<InlineArray<size, Element>, Context>
    where Element: Decodable, Element.DecodingContext == Void {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.decode(InlineArray<size, Element>.self)
            },
            decodeJSON: { decoder, _ throws(DecodingError) in
                try decoder.decode(InlineArray<size, Element>.self)
            },
        )
    }

    @inlinable
    @inline(always)
    public static func decode<K, V>(_ type: [K: V].Type) -> ContainerValueDecoder<[K: V], Context>
    where K: CodingKeyRepresentable, V: Decodable, V.DecodingContext == Void {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.decode([K: V].self)
            },
            decodeJSON: { decoder, _ throws(DecodingError) in
                try decoder.decode([K: V].self)
            },
        )
    }

    @inlinable
    @inline(always)
    public static func decode<K, V>(
        _ type: KeyValuePairs<K, V>.Type
    ) -> ContainerValueDecoder<KeyValuePairs<K, V>, Context>
    where K: CodingKeyRepresentable, V: Decodable, V.DecodingContext == Void {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.decode(KeyValuePairs<K, V>.self)
            },
            decodeJSON: { decoder, _ throws(DecodingError) in
                try decoder.decode(KeyValuePairs<K, V>.self)
            },
        )
    }

    @inlinable
    @inline(always)
    public static func decode<K: CodingKey, T: ~Copyable>(
        keyedBy type: K.Type,
        body: @escaping (inout AnyKeyedDecodingContainer<K>) throws(DecodingError) -> T,
    ) -> ContainerValueDecoder<T, Context> {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.decode(keyedBy: type, body: body)
            },
            decodeJSON: { decoder, _ throws(DecodingError) in
                try decoder.decode(keyedBy: type, body: body)
            },
        )
    }

    @inlinable
    @inline(always)
    public static func decode<T: ~Copyable>(
        body: @escaping (inout AnyUnkeyedDecodingContainer) throws(DecodingError) -> T
    ) -> ContainerValueDecoder<T, Context> {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.decode(body: body)
            },
            decodeJSON: { decoder, _ throws(DecodingError) in
                try decoder.decode(body: body)
            },
        )
    }
}

extension ContainerValueDecoder where Context: ~Copyable & ~Escapable {

    @inlinable
    @inline(always)
    public static func decode(
        _ body: @escaping (inout any Decoder & ~Escapable, inout Context) throws(DecodingError) -> Out
    ) -> ContainerValueDecoder<Out, Context> {
        return .init(
            _decode: { decoder, context throws(DecodingError) in
                try body(&decoder, &context)
            },
            decodeJSON: { decoder, context throws(DecodingError) in
                try decoder.withAnyDecoder { anyDecoder throws(DecodingError) in
                    try body(&anyDecoder, &context)
                }
            },
        )
    }

    @inlinable
    @inline(always)
    public static func decode(_ type: Out.Type) -> ContainerValueDecoder<Out, Context>
    where Out: Decodable, Out.DecodingContext == Context {
        return .init(
            _decode: { decoder, context throws(DecodingError) in
                try decoder.decode(Out.self, with: &context)
            },
            decodeJSON: { decoder, context throws(DecodingError) in
                try decoder.decode(Out.self, with: &context)
            },
        )
    }

    @inlinable
    @inline(always)
    @_disfavoredOverload
    public static func decode(_ type: Out.Type) -> ContainerValueDecoder<Out, Context>
    where Out: Decodable, Out.DecodingContext == Void {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.decode(Out.self)
            },
            decodeJSON: { decoder, _ throws(DecodingError) in
                try decoder.decode(Out.self)
            },
        )
    }

}
