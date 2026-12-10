public struct ContainerValueEncoder<Value, Context: ~Copyable & ~Escapable> {
    @usableFromInline
    let encode:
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
}

extension ContainerValueEncoder where Context: ~Copyable & ~Escapable {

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
