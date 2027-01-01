/// A description of how to encode one value into a container.
///
/// Used with ``KeyedEncodingContainer`` and ``UnkeyedEncodingContainer`` to
/// encode several values in a single call, as a pack.
public struct ContainerValueEncoder<Value: ~Copyable, Context: ~Copyable & ~Escapable> {
    @usableFromInline
    package let encode:
        (
            inout any Encoder & ~Copyable & ~Escapable,
            inout Context
        ) throws(EncodingError) -> Void

    @usableFromInline
    init(
        encode:
            @escaping (
                inout any Encoder & ~Copyable & ~Escapable,
                inout Context
            ) throws(EncodingError) -> Void
    ) {
        self.encode = encode
    }

    @usableFromInline
    package func callAsFunction(
        _ encoder: inout any Encoder & ~Copyable & ~Escapable,
        with context: inout Context,
    ) throws(EncodingError) {
        try encode(&encoder, &context)
    }
}

extension ContainerValueEncoder where Context == Void {

    @inlinable
    @inline(always)
    public static func encode<T: Encodable>(_ value: T) -> ContainerValueEncoder<T, Context>
    where T.EncodingContext == Void {
        return .init { encoder, _ throws(EncodingError) in
            var context: Void = ()
            try encoder.encode(value, with: &context)
        }
    }

    @inlinable
    @inline(always)
    public static func encode(
        _ body: @escaping (inout any Encoder & ~Copyable & ~Escapable) throws(EncodingError) -> Void
    ) -> ContainerValueEncoder<Void, Context> {
        return .init { encoder, _ throws(EncodingError) in
            try body(&encoder)
        }
    }

    @inlinable
    @inline(always)
    public static func encode<Element>(
        _ value: [Element]
    ) -> ContainerValueEncoder<[Element], Context>
    where Element: Encodable, Element.EncodingContext == Void {
        return .init { encoder, _ throws(EncodingError) in
            var context: Void = ()
            try encoder.encode(value, with: &context)
        }
    }

    @inlinable
    @inline(always)
    public static func encode<let size: Int, Element>(
        _ value: InlineArray<size, Element>
    ) -> ContainerValueEncoder<InlineArray<size, Element>, Context>
    where Element: Encodable, Element.EncodingContext == Void {
        return .init { encoder, _ throws(EncodingError) in
            var context: Void = ()
            try encoder.encode(value, with: &context)
        }
    }

    @inlinable
    @inline(always)
    public static func encode<K, V>(
        _ value: [K: V]
    ) -> ContainerValueEncoder<[K: V], Context>
    where K: CodingKeyRepresentable, V: Encodable, V.EncodingContext == Void {
        return .init { encoder, _ throws(EncodingError) in
            var context: Void = ()
            try encoder.encode(value, with: &context)
        }
    }

    @inlinable
    @inline(always)
    public static func encode<K, V>(
        _ value: KeyValuePairs<K, V>
    ) -> ContainerValueEncoder<KeyValuePairs<K, V>, Context>
    where K: CodingKeyRepresentable, V: Encodable, V.EncodingContext == Void {
        return .init { encoder, _ throws(EncodingError) in
            var context: Void = ()
            try encoder.encode(value, with: &context)
        }
    }

    @inlinable
    @inline(always)
    public static func container<K: CodingKey>(
        keyedBy type: K.Type,
        body: @escaping (inout AnyKeyedEncodingContainer<K>) throws(EncodingError) -> Void,
    ) -> ContainerValueEncoder<Void, Context> {
        return .init { encoder, _ throws(EncodingError) in
            var container = try encoder.container(keyedBy: type)
            try body(&container)
            try container.finish()
        }
    }

    @inlinable
    @inline(always)
    public static func container(
        body: @escaping (inout AnyUnkeyedEncodingContainer) throws(EncodingError) -> Void
    ) -> ContainerValueEncoder<Void, Context> {
        return .init { encoder, _ throws(EncodingError) in
            var container = try encoder.container()
            try body(&container)
            try container.finish()
        }
    }
}

extension ContainerValueEncoder where Context: ~Copyable & ~Escapable {

    @inlinable
    @inline(always)
    public static func encode(
        _ body: @escaping (inout any Encoder & ~Copyable & ~Escapable, inout Context) throws(EncodingError) -> Void
    ) -> ContainerValueEncoder<Void, Context> {
        return .init { encoder, context throws(EncodingError) in
            try body(&encoder, &context)
        }
    }

    @inlinable
    @inline(always)
    public static func encode<T: Encodable>(_ value: T) -> ContainerValueEncoder<T, Context>
    where T.EncodingContext == Context {
        return .init { encoder, context throws(EncodingError) in
            try encoder.encode(value, with: &context)
        }
    }

    @inlinable
    @inline(always)
    @_disfavoredOverload
    public static func encode<T: Encodable>(_ value: T) -> ContainerValueEncoder<T, Context>
    where T.EncodingContext == Void {
        return .init { encoder, _ throws(EncodingError) in
            var context: Void = ()
            try encoder.encode(value, with: &context)
        }
    }
}
