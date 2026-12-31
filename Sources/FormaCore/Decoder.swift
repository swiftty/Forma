public import struct Foundation::CGFloat
public import struct Foundation::Data
public import struct Foundation::Date

/// A type that can be decoded from a serialized representation.
///
/// This is Forma's `Decodable`, which is separate from the standard library's
/// `Decodable`. A conformance decodes itself from a decoder passed as
/// `inout some Decoder & ~Escapable` and reports failures as ``DecodingError``.
///
/// The `@Decodable` macro generates conformances for structures and
/// `RawRepresentable` types.
public protocol Decodable: ~Copyable {
    associatedtype DecodingContext: ~Copyable & ~Escapable = Void

    init(from decoder: inout some Decoder & ~Escapable, context: inout DecodingContext) throws(DecodingError)
}

// MARK: -

/// A type that decodes values from a serialized representation.
///
/// Decoders are `~Escapable`: they may borrow the storage of the input. Every
/// decoding method is `mutating` and advances the decoder's position.
public protocol Decoder: ~Escapable {
    /// The location of the decoder in the document, from the root.
    var codingPath: CodingPath { get }

    @_lifetime(self: copy self)
    mutating func decode<T>(
        _ type: T.Type,
        with context: inout T.DecodingContext,
    ) throws(DecodingError) -> T
    where T: Decodable & ~Copyable

    @_lifetime(self: copy self)
    mutating func decode<Element>(
        _ type: [Element].Type,
        with context: inout Element.DecodingContext,
    ) throws(DecodingError) -> [Element]
    where Element: Decodable

    @_lifetime(self: copy self)
    mutating func decode<let size: Int, Element>(
        _ type: InlineArray<size, Element>.Type,
        with context: inout Element.DecodingContext,
    ) throws(DecodingError) -> InlineArray<size, Element>
    where Element: Decodable

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: [Key: Value].Type,
        with context: inout Value.DecodingContext,
    ) throws(DecodingError) -> [Key: Value]
    where Key: CodingKeyRepresentable, Value: Decodable

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: KeyValuePairs<Key, Value>.Type,
        with context: inout Value.DecodingContext,
    ) throws(DecodingError) -> KeyValuePairs<Key, Value>
    where Key: CodingKeyRepresentable, Value: Decodable

    // where DecodingContext == Void
    @_lifetime(self: copy self)
    mutating func decode<T>(
        _ type: T.Type
    ) throws(DecodingError) -> T
    where T: Decodable & ~Copyable, T.DecodingContext == Void

    @_lifetime(self: copy self)
    mutating func decode<Element>(
        _ type: [Element].Type
    ) throws(DecodingError) -> [Element]
    where Element: Decodable, Element.DecodingContext == Void

    @_lifetime(self: copy self)
    mutating func decode<let size: Int, Element>(
        _ type: InlineArray<size, Element>.Type
    ) throws(DecodingError) -> InlineArray<size, Element>
    where Element: Decodable, Element.DecodingContext == Void

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: [Key: Value].Type
    ) throws(DecodingError) -> [Key: Value]
    where Key: CodingKeyRepresentable, Value: Decodable, Value.DecodingContext == Void

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: KeyValuePairs<Key, Value>.Type
    ) throws(DecodingError) -> KeyValuePairs<Key, Value>
    where Key: CodingKeyRepresentable, Value: Decodable, Value.DecodingContext == Void

    ///
    @_lifetime(self: copy self)
    mutating func decode(_ type: Bool.Type) throws(DecodingError) -> Bool

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int.Type) throws(DecodingError) -> Int

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int8.Type) throws(DecodingError) -> Int8

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int16.Type) throws(DecodingError) -> Int16

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int32.Type) throws(DecodingError) -> Int32

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int64.Type) throws(DecodingError) -> Int64

    @_lifetime(self: copy self)
    mutating func decode(_ type: Int128.Type) throws(DecodingError) -> Int128

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt.Type) throws(DecodingError) -> UInt

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt8.Type) throws(DecodingError) -> UInt8

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt16.Type) throws(DecodingError) -> UInt16

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt32.Type) throws(DecodingError) -> UInt32

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt64.Type) throws(DecodingError) -> UInt64

    @_lifetime(self: copy self)
    mutating func decode(_ type: UInt128.Type) throws(DecodingError) -> UInt128

    @_lifetime(self: copy self)
    mutating func decode(_ type: Float.Type) throws(DecodingError) -> Float

    @_lifetime(self: copy self)
    mutating func decode(_ type: Double.Type) throws(DecodingError) -> Double

    @_lifetime(self: copy self)
    mutating func decode(_ type: CGFloat.Type) throws(DecodingError) -> CGFloat

    @_lifetime(self: copy self)
    mutating func decode(_ type: Float16.Type) throws(DecodingError) -> Float16

    @_lifetime(self: copy self)
    mutating func decode(_ type: String.Type) throws(DecodingError) -> String

    @_lifetime(self: copy self)
    mutating func decode(_ type: Date.Type) throws(DecodingError) -> Date

    @_lifetime(self: copy self)
    mutating func decode(_ type: Data.Type) throws(DecodingError) -> Data

    @_lifetime(self: copy self)
    mutating func decodeNil() throws(DecodingError) -> Bool

    @_lifetime(copy self)
    mutating func container<Key: CodingKey>(
        keyedBy type: Key.Type
    ) throws(DecodingError) -> AnyKeyedDecodingContainer<Key>

    @_lifetime(self: copy self)
    mutating func container<T: ~Copyable>(
        body: (inout AnyUnkeyedDecodingContainer) throws(DecodingError) -> T
    ) throws(DecodingError) -> T
}

// MARK: - context-free decoding

public extension Decoder where Self: ~Escapable {
    /// Calls `body` with the keyed container for the decoded object.
    ///
    /// This closure-based form is a convenience over ``container(keyedBy:)``
    /// for code that decodes the container as a whole.
    @_lifetime(self: copy self)
    mutating func container<Key: CodingKey, T: ~Copyable>(
        keyedBy type: Key.Type,
        body: (inout AnyKeyedDecodingContainer<Key>) throws(DecodingError) -> T,
    ) throws(DecodingError) -> T {
        var container = try container(keyedBy: type)
        return try body(&container)
    }

    @_lifetime(self: copy self)
    mutating func decode<T>(
        _ type: T.Type
    ) throws(DecodingError) -> T
    where T: Decodable & ~Copyable, T.DecodingContext == Void {
        var context: Void = ()
        return try decode(type, with: &context)
    }

    @_lifetime(self: copy self)
    mutating func decode<Element>(
        _ type: [Element].Type
    ) throws(DecodingError) -> [Element]
    where Element: Decodable, Element.DecodingContext == Void {
        var context: Void = ()
        return try decode(type, with: &context)
    }

    @_lifetime(self: copy self)
    mutating func decode<let size: Int, Element>(
        _ type: InlineArray<size, Element>.Type
    ) throws(DecodingError) -> InlineArray<size, Element>
    where Element: Decodable, Element.DecodingContext == Void {
        var context: Void = ()
        return try decode(type, with: &context)
    }

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: [Key: Value].Type
    ) throws(DecodingError) -> [Key: Value]
    where Key: CodingKeyRepresentable, Value: Decodable, Value.DecodingContext == Void {
        var context: Void = ()
        return try decode(type, with: &context)
    }

    @_lifetime(self: copy self)
    mutating func decode<Key, Value>(
        _ type: KeyValuePairs<Key, Value>.Type
    ) throws(DecodingError) -> KeyValuePairs<Key, Value>
    where Key: CodingKeyRepresentable, Value: Decodable, Value.DecodingContext == Void {
        var context: Void = ()
        return try decode(type, with: &context)
    }
}

extension Decoder where Self: ~Escapable {
    /// Calls `body` with an existential view of this decoder.
    ///
    /// `body` may mutate the decoder through the existential; the concrete
    /// decoder is written back afterwards, also when `body` throws.
    @usableFromInline
    @_lifetime(self: copy self)
    package mutating func withAnyDecoder<R: ~Copyable, E: Error>(
        _ body: (inout any Decoder & ~Escapable) throws(E) -> R
    ) throws(E) -> R {
        var erased: any Decoder & ~Escapable = self
        do {
            let result = try body(&erased)
            self = erased as! Self
            return result
        } catch {
            self = erased as! Self
            throw error
        }
    }
}

// MARK: - JSONKeyedDecodingContainer

/// A field yielded while iterating a keyed decoding container.
///
/// `key` is `nil` when the source contains a key that does not map to `Key`,
/// such as an unknown member of an object or a key rejected by the key decoding
/// strategy. Unknown fields are skipped with
/// ``KeyedDecodingContainer/skipField(_:)``.
public struct KeyedDecodingField<Key: CodingKey> {
    /// The decoded key, or `nil` when the key is not a member of `Key`.
    @inlinable
    public var key: Key? {
        _key
    }

    @usableFromInline
    package let _key: Key?

    @usableFromInline
    package let _index: Int

    @usableFromInline
    package init(key: Key?, index: Int) {
        self._key = key
        self._index = index
    }
}

/// A container of keyed values, such as the members of a JSON object.
///
/// Iterate the fields with ``nextField()``, decode the ones whose keys are
/// known with ``decodeField(_:as:)``, and skip the rest with ``skipField(_:)``.
public protocol KeyedDecodingContainer<Key>: ~Escapable {
    associatedtype Key: CodingKey

    /// The location of the container in the document, from the root.
    var codingPath: CodingPath { get }

    /// Returns the next field in the source, or `nil` when the container is
    /// exhausted.
    @_lifetime(self: copy self)
    mutating func nextField() -> KeyedDecodingField<Key>?

    /// Skips the value of `field` without decoding it.
    @_lifetime(self: copy self)
    mutating func skipField(_ field: KeyedDecodingField<Key>) throws(DecodingError)

    /// Decodes the value of `field` as `Value`.
    @_lifetime(self: copy self)
    mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: KeyedDecodingField<Key>,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context

    @_lifetime(self: copy self)
    mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
        with context: inout Context,
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Context>)),
    ) throws(DecodingError) -> U

    @_lifetime(self: copy self)
    mutating func decode<each T, U: ~Copyable>(
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Void>)),
    ) throws(DecodingError) -> U

    /// Decodes the value at `key`, then decodes the rest of the container with
    /// `body`.
    ///
    /// This is the building block for discriminated unions: the discriminator
    /// decides which fields exist and how they are typed. The container passed
    /// to `body` replays the remaining values, so fields may appear before the
    /// discriminator in the source.
    @_lifetime(self: copy self)
    mutating func decode<Context: ~Copyable & ~Escapable, Discriminator: Decodable, Result: ~Copyable>(
        with context: inout Context,
        _ type: Discriminator.Type,
        forKey key: Key,
        to body: (Discriminator, inout AnyKeyedDecodingContainer<Key>, inout Context) throws(DecodingError) -> Result,
    ) throws(DecodingError) -> Result
    where Discriminator.DecodingContext == Context
}

extension KeyedDecodingContainer where Self: ~Escapable {

    /// Decodes the value of `field` as `Value` for context-free types.
    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField<Value: Decodable & ~Copyable>(
        _ field: KeyedDecodingField<Key>,
        as type: Value.Type,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Void {
        var context: Void = ()
        return try decodeField(field, as: type, with: &context)
    }

    /// Decodes the value of `field` as `Value` for context-free types while
    /// another decoding context is in scope.
    @inlinable
    @inline(always)
    @_disfavoredOverload
    @_lifetime(self: copy self)
    public mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: KeyedDecodingField<Key>,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Void {
        try decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<each T, U: ~Copyable>(
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Void>)),
    ) throws(DecodingError) -> U {
        var context: Void = ()
        return try decode(with: &context, to: body, (repeat each props))
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<T: Decodable>(
        _ type: T.Type,
        forKey key: Key,
    ) throws(DecodingError) -> T
    where T.DecodingContext == Void {
        try decode(to: { (value: T) in value }, (key, .decode(T.self)))
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<T: Decodable, Context: ~Copyable & ~Escapable>(
        _ type: T.Type,
        forKey key: Key,
        with context: inout Context,
    ) throws(DecodingError) -> T
    where T.DecodingContext == Context {
        try decode(with: &context, to: { (value: T) in value }, (key, .decode(T.self)))
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<Discriminator: Decodable, Result: ~Copyable>(
        _ type: Discriminator.Type,
        forKey key: Key,
        to body: (Discriminator, inout AnyKeyedDecodingContainer<Key>) throws(DecodingError) -> Result,
    ) throws(DecodingError) -> Result
    where Discriminator.DecodingContext == Void {
        var context: Void = ()
        return try decode(with: &context, type, forKey: key) {
            discriminator, payload, _ throws(DecodingError) in
            try body(discriminator, &payload)
        }
    }

    /// The default implementation reports that the container cannot replay
    /// values. Formats whose source can be re-read override it.
    @_lifetime(self: copy self)
    public mutating func decode<Context: ~Copyable & ~Escapable, Discriminator: Decodable, Result: ~Copyable>(
        with context: inout Context,
        _ type: Discriminator.Type,
        forKey key: Key,
        to body: (Discriminator, inout AnyKeyedDecodingContainer<Key>, inout Context) throws(DecodingError) -> Result,
    ) throws(DecodingError) -> Result
    where Discriminator.DecodingContext == Context {
        throw .dataCorrupted(
            .init(
                codingPath: codingPath,
                debugDescription: "Discriminated decoding is not supported by \(Self.self).",
            )
        )
    }
}

@inlinable
@inline(always)
func _isVoidType<T>(_ type: T.Type) -> Bool {
    type is Void.Type
}

@inlinable
@inline(always)
func _packElementCount<T>(_ type: T.Type) -> Int {
    1
}

/// A keyed decoding container that can decode one property at a time.
///
/// `AnyKeyedDecodingContainer` forwards ordinary pack decodes through this
/// requirement instead of passing the whole pack across the existential
/// boundary: a whole-pack call forces the runtime to look up the tuple
/// metadata of the pack element and prevents the concrete implementation
/// from being inlined, while a single-element call is a plain witness
/// dispatch. A pack holding a single `Void` property is the macro's
/// wildcard decoder and must keep going through the whole-pack method.
@usableFromInline
package protocol SingleElementKeyedDecodingContainer<Key>: KeyedDecodingContainer, ~Escapable {

    @_lifetime(self: copy self)
    mutating func decode<Value, Context: ~Copyable & ~Escapable>(
        _ decoder: ContainerValueDecoder<Value, Context>,
        forKey key: Key,
        with context: inout Context,
    ) throws(DecodingError) -> Value

    /// Decodes every key in the object through a single `Void` decoder.
    ///
    /// This is the macro's wildcard decoder: the decoder inspects the coding
    /// path to decide what to decode for each key. It is kept separate from
    /// the pack method so a wildcard pack does not pay for the pack's tuple
    /// metadata lookup across the existential boundary.
    @_lifetime(self: copy self)
    mutating func decodeWildcard<Context: ~Copyable & ~Escapable>(
        with context: inout Context,
        _ decoder: ContainerValueDecoder<Void, Context>,
    ) throws(DecodingError)
}

/// A type-erased keyed decoding container.
public struct AnyKeyedDecodingContainer<Key: CodingKey>: KeyedDecodingContainer<Key>, ~Escapable {

    @inlinable
    @inline(always)
    public var codingPath: CodingPath {
        inner.codingPath
    }

    @usableFromInline
    var inner: any SingleElementKeyedDecodingContainer<Key> & ~Escapable

    @usableFromInline
    @_lifetime(copy container)
    package init(_ container: consuming any SingleElementKeyedDecodingContainer<Key> & ~Escapable) {
        self.inner = container
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func nextField() -> KeyedDecodingField<Key>? {
        inner.nextField()
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func skipField(_ field: KeyedDecodingField<Key>) throws(DecodingError) {
        try inner.skipField(field)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: KeyedDecodingField<Key>,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context {
        try inner.decodeField(field, as: type, with: &context)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
        with context: inout Context,
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Context>)),
    ) throws(DecodingError) -> U {
        // A single `Void` property is the wildcard decoder: it consumes every
        // key in the object, so it cannot be split into single-element calls.
        var elementCount = 0
        repeat elementCount += _packElementCount((each T).self)
        var isWildcard = true
        repeat isWildcard = isWildcard && _isVoidType((each T).self)
        if elementCount == 1 && isWildcard {
            // The single element's decoder is a `Void` decoder, but that is
            // only known after the runtime check above. `ContainerValueDecoder`
            // has the same layout for every value type, so the cast is safe.
            repeat try inner.decodeWildcard(
                with: &context,
                unsafeBitCast((each props).value, to: ContainerValueDecoder<Void, Context>.self),
            )
            return body(repeat unsafeBitCast((), to: (each T).self))
        }
        return body(
            repeat try inner.decode(
                (each props).value,
                forKey: (each props).key,
                with: &context,
            )
        )
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<Value, Context: ~Copyable & ~Escapable>(
        _ decoder: ContainerValueDecoder<Value, Context>,
        forKey key: Key,
        with context: inout Context,
    ) throws(DecodingError) -> Value {
        try inner.decode(decoder, forKey: key, with: &context)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeWildcard<Context: ~Copyable & ~Escapable>(
        with context: inout Context,
        _ decoder: ContainerValueDecoder<Void, Context>,
    ) throws(DecodingError) {
        try inner.decodeWildcard(with: &context, decoder)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<Context: ~Copyable & ~Escapable, Discriminator: Decodable, Result: ~Copyable>(
        with context: inout Context,
        _ type: Discriminator.Type,
        forKey key: Key,
        to body: (Discriminator, inout AnyKeyedDecodingContainer<Key>, inout Context) throws(DecodingError) -> Result,
    ) throws(DecodingError) -> Result
    where Discriminator.DecodingContext == Context {
        try inner.decode(with: &context, type, forKey: key, to: body)
    }
}

// MARK: - JSONUnkeyedDecodingContainer

/// A container of ordered values, such as the elements of a JSON array.
///
/// Values are decoded as a pack of ``ContainerValueDecoder`` values, one per
/// index, and passed to a closure that builds the result.
public protocol UnkeyedDecodingContainer: ~Escapable {

    /// The location of the container in the document, from the root.
    var codingPath: CodingPath { get }

    @_lifetime(self: copy self)
    mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
        with context: inout Context,
        to body: (repeat each T) -> U,
        _ props: (repeat (index: Int, value: ContainerValueDecoder<each T, Context>)),
    ) throws(DecodingError) -> U

    @_lifetime(self: copy self)
    mutating func decode<each T, U: ~Copyable>(
        to body: (repeat each T) -> U,
        _ props: (repeat (index: Int, value: ContainerValueDecoder<each T, Void>)),
    ) throws(DecodingError) -> U
}

extension UnkeyedDecodingContainer where Self: ~Escapable {

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<each T, U: ~Copyable>(
        to body: (repeat each T) -> U,
        _ props: (repeat (index: Int, value: ContainerValueDecoder<each T, Void>)),
    ) throws(DecodingError) -> U {
        var context: Void = ()
        return try decode(with: &context, to: body, (repeat each props))
    }
}

/// A type-erased unkeyed decoding container.
public struct AnyUnkeyedDecodingContainer: UnkeyedDecodingContainer, ~Escapable {

    @inlinable
    @inline(always)
    public var codingPath: CodingPath {
        inner.codingPath
    }

    @usableFromInline
    var inner: any UnkeyedDecodingContainer & ~Escapable

    @usableFromInline
    @_lifetime(copy container)
    package init(_ container: consuming any UnkeyedDecodingContainer & ~Escapable) {
        self.inner = container
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
        with context: inout Context,
        to body: (repeat each T) -> U,
        _ props: (repeat (index: Int, value: ContainerValueDecoder<each T, Context>)),
    ) throws(DecodingError) -> U {
        try inner.decode(with: &context, to: body, (repeat each props))
    }
}

// MARK: - primitive types
extension Bool: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Self.self)
    }
}

extension String: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Self.self)
    }
}

// MARK: integer types

extension Int: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Self.self)
    }
}

extension Int8: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Int8.self)
    }
}

extension Int16: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Int16.self)
    }
}

extension Int32: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Int32.self)
    }
}

extension Int64: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Int64.self)
    }
}

extension Int128: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Int128.self)
    }
}

extension UInt: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt.self)
    }
}

extension UInt8: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt8.self)
    }
}

extension UInt16: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt16.self)
    }
}

extension UInt32: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt32.self)
    }
}

extension UInt64: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt64.self)
    }
}

extension UInt128: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(UInt128.self)
    }
}

// MARK: floating point types

extension Float: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Float.self)
    }
}

extension Double: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Double.self)
    }
}

extension CGFloat: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(CGFloat.self)
    }
}

extension Float16: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Float16.self)
    }
}

// MARK: optional

extension Optional: Decodable where Wrapped: Decodable {
    public typealias DecodingContext = Wrapped.DecodingContext

    @inline(always)
    @inlinable
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout Wrapped.DecodingContext,
    ) throws(DecodingError) {
        if try decoder.decodeNil() {
            self = .none
        } else {
            self = .some(try decoder.decode(Wrapped.self, with: &context))
        }
    }
}

// MARK: array

extension Array: Decodable where Element: Decodable {
    public typealias DecodingContext = Element.DecodingContext

    @inline(always)
    @inlinable
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout DecodingContext,
    ) throws(DecodingError) {
        self = try decoder.decode(Self.self, with: &context)
    }
}

extension InlineArray: Decodable where Element: Decodable {
    public typealias DecodingContext = Element.DecodingContext

    @inline(always)
    @inlinable
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout DecodingContext,
    ) throws(DecodingError) {
        self = try decoder.decode(Self.self, with: &context)
    }
}

// MARK: dictionary

extension Dictionary: Decodable where Key: CodingKeyRepresentable, Value: Decodable {
    public typealias DecodingContext = Value.DecodingContext

    @inline(always)
    @inlinable
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout DecodingContext,
    ) throws(DecodingError) {
        self = try decoder.decode(Self.self, with: &context)
    }
}

extension KeyValuePairs: Decodable where Key: CodingKeyRepresentable, Value: Decodable {
    public typealias DecodingContext = Value.DecodingContext

    @inline(always)
    @inlinable
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout DecodingContext,
    ) throws(DecodingError) {
        self = try decoder.decode(Self.self, with: &context)
    }
}

// MARK: raw representable

extension RawRepresentable where Self: Decodable, RawValue: Decodable {
    public typealias DecodingContext = RawValue.DecodingContext

    @inline(always)
    @inlinable
    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout RawValue.DecodingContext,
    ) throws(DecodingError) {
        let rawValue = try decoder.decode(RawValue.self, with: &context)
        guard let result = Self.init(rawValue: rawValue) else {
            throw .dataCorrupted(
                .init(
                    codingPath: decoder.codingPath,
                    debugDescription: "Invalid raw value \(rawValue) for tyoe \(Self.self)",
                )
            )
        }

        self = result
    }
}

// MARK: date

extension Date: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Self.self)
    }
}

// MARK: data

extension Data: Decodable {
    @inline(always)
    @inlinable
    public init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self = try decoder.decode(Self.self)
    }
}
