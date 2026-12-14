/// A description of how to decode one value from a container.
///
/// Used with ``KeyedDecodingContainer`` and ``UnkeyedDecodingContainer`` to
/// decode several values in a single call, as a pack.
public struct ContainerValueDecoder<Out: ~Copyable, Context: ~Copyable & ~Escapable> {
    @usableFromInline
    let _decode: (inout any Decoder & ~Escapable, inout Context) throws(DecodingError) -> Out

    @usableFromInline
    init(_decode: @escaping (inout any Decoder & ~Escapable, inout Context) throws(DecodingError) -> Out) {
        self._decode = _decode
    }

    @inlinable
    @inline(always)
    package func callAsFunction(
        _ decoder: inout any Decoder & ~Escapable,
        with context: inout Context,
    ) throws(DecodingError) -> Out {
        try _decode(&decoder, &context)
    }

    /// Calls the decoder with its concrete type.
    ///
    /// ``_decode`` is declared over an existential so that it can be stored
    /// independently of the decoder. Swift requires an `inout` existential
    /// argument to be declared as the existential type, so this overload
    /// performs the round-trip while keeping the concrete type at the call
    /// site.
    @usableFromInline
    package func callAsFunction<D: Decoder & ~Escapable>(
        _ decoder: inout D,
        with context: inout Context,
    ) throws(DecodingError) -> Out {
        try decoder.withAnyDecoder { erased throws(DecodingError) in
            try _decode(&erased, &context)
        }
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
            }
        )
    }

    @inlinable
    @inline(always)
    public static func decode<Element>(_ type: [Element].Type) -> ContainerValueDecoder<[Element], Context>
    where Element: Decodable, Element.DecodingContext == Void {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.decode([Element].self)
            }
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
            }
        )
    }

    @inlinable
    @inline(always)
    public static func decode<K, V>(_ type: [K: V].Type) -> ContainerValueDecoder<[K: V], Context>
    where K: CodingKeyRepresentable, V: Decodable, V.DecodingContext == Void {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.decode([K: V].self)
            }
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
            }
        )
    }

    @inlinable
    @inline(always)
    public static func container<K: CodingKey, T: ~Copyable>(
        keyedBy type: K.Type,
        body: @escaping (inout AnyKeyedDecodingContainer<K>) throws(DecodingError) -> T,
    ) -> ContainerValueDecoder<T, Context> {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.container(keyedBy: type, body: body)
            }
        )
    }

    @inlinable
    @inline(always)
    public static func container<T: ~Copyable>(
        body: @escaping (inout AnyUnkeyedDecodingContainer) throws(DecodingError) -> T
    ) -> ContainerValueDecoder<T, Context> {
        return .init(
            _decode: { decoder, _ throws(DecodingError) in
                try decoder.container(body: body)
            }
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
            }
        )
    }

    @inlinable
    @inline(always)
    public static func decode(_ type: Out.Type) -> ContainerValueDecoder<Out, Context>
    where Out: Decodable, Out.DecodingContext == Context {
        return .init(
            _decode: { decoder, context throws(DecodingError) in
                try decoder.decode(Out.self, with: &context)
            }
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
            }
        )
    }

}
