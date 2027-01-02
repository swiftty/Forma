public import struct Foundation::CGFloat
public import struct Foundation::Data
public import struct Foundation::Date

// MARK: - KeyedDecodingContainer

/// A field yielded while iterating a keyed decoding container.
///
/// `key` is `nil` when the source contains a key that does not map to `Key`,
/// such as an unknown member of an object or a key rejected by the key decoding
/// strategy. Unknown fields are skipped with
/// ``KeyedDecodingContainer/skipField(_:)``.
public struct KeyedDecodingField<Key: CodingKey>: ~Copyable, ~Escapable {
    /// The decoded key, or `nil` when the key is not a member of `Key`.
    ///
    /// Stored rather than computed so that `switch field.key` borrows only
    /// the key storage instead of copying the noncopyable field.
    public let key: Key?

    @usableFromInline
    @_lifetime(immortal)
    package init(key: Key?) {
        self.key = key
    }

    @inlinable
    package consuming func consume() {
        #if DEBUG
            token.consume()
        #endif
    }

    #if DEBUG
        @usableFromInline
        struct Token: ~Copyable, ~Escapable {
            // Debug-only trap: an unconditional `deinit` (and the `consume()`
            // calls that suppress it) makes every field non-trivially
            // destructible and measurably slows release decoding, so the
            // detection is compiled out of release builds.
            deinit {
                fatalError(
                    "KeyedDecodingField was dropped without being passed to skipField or decodeField."
                )
            }

            @usableFromInline
            package consuming func consume() {
                discard self
            }
        }

        @usableFromInline
        var token = Token()

    #endif
}

/// A container of keyed values, such as the members of a JSON object.
///
/// Iterate the fields with ``nextField()``, decode the ones whose keys are
/// known with ``decodeField(_:as:)``, and skip the rest with ``skipField(_:)``.
public protocol KeyedDecodingContainer<Key>: ~Escapable {
    associatedtype Key: CodingKey

    /// The location of the container in the document, from the root.
    var codingPath: CodingPath { get }

    /// Returns the coding path of the value for `key`: this container's
    /// `codingPath` with `key` appended.
    ///
    /// Use it to report errors for fields that were not decoded, such as
    /// passing the path of a missing required field as the `codingPath`
    /// of `Optional.orDataCorrupted(codingPath:debugDescription:)`.
    func codingPath(appending key: Key) -> CodingPath

    /// Returns the next field in the source, or `nil` when the container is
    /// exhausted.
    @_lifetime(immortal)
    mutating func nextField() throws(DecodingError) -> KeyedDecodingField<Key>?

    /// Skips the value of `field` without decoding it.
    @_lifetime(self: copy self)
    mutating func skipField(_ field: consuming KeyedDecodingField<Key>) throws(DecodingError)

    /// Decodes the value of `field` as `Value`.
    @_lifetime(self: copy self)
    mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: consuming KeyedDecodingField<Key>,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context

    /// Decodes the value of `field` as a primitive type.
    ///
    /// Non-generic overloads for the primitive types, so decoding them does
    /// not go through the generic `decodeField(_:as:with:)` witness, whose
    /// generic metadata lookup dominates small-object decoding. Containers
    /// that do not specialize these fall back to the generic form.
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Bool.Type) throws(DecodingError)
        -> Bool

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int.Type) throws(DecodingError)
        -> Int

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int8.Type) throws(DecodingError)
        -> Int8

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int16.Type) throws(DecodingError)
        -> Int16

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int32.Type) throws(DecodingError)
        -> Int32

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int64.Type) throws(DecodingError)
        -> Int64

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int128.Type) throws(DecodingError)
        -> Int128

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt.Type) throws(DecodingError)
        -> UInt

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt8.Type) throws(DecodingError)
        -> UInt8

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt16.Type) throws(DecodingError)
        -> UInt16

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt32.Type) throws(DecodingError)
        -> UInt32

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt64.Type) throws(DecodingError)
        -> UInt64

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt128.Type) throws(DecodingError)
        -> UInt128

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Float.Type) throws(DecodingError)
        -> Float

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Double.Type) throws(DecodingError)
        -> Double

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: CGFloat.Type) throws(DecodingError)
        -> CGFloat

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Float16.Type) throws(DecodingError)
        -> Float16

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: String.Type) throws(DecodingError)
        -> String

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Date.Type) throws(DecodingError)
        -> Date

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Data.Type) throws(DecodingError)
        -> Data
}

extension KeyedDecodingContainer where Self: ~Escapable {

    @inlinable
    @inline(always)
    public func codingPath(appending key: Key) -> CodingPath {
        codingPath.appending(.init(key: key))
    }

    /// Decodes the value of `field` as `Value` for context-free types.
    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField<Value: Decodable & ~Copyable>(
        _ field: consuming KeyedDecodingField<Key>,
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
        _ field: consuming KeyedDecodingField<Key>,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Void {
        try decodeField(field, as: type)
    }

    // MARK: - primitive field overloads

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func _decodePrimitiveFieldDefault<Value: Decodable & ~Copyable>(
        _ field: consuming KeyedDecodingField<Key>,
        as type: Value.Type,
    ) throws(DecodingError) -> Value where Value.DecodingContext == Void {
        var context: Void = ()
        return try decodeField(field, as: type, with: &context)
    }

    /// Default primitive `decodeField` implementations, falling back to the
    /// generic form. Containers that decode primitives directly override
    /// these.
    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Bool.Type)
        throws(DecodingError) -> Bool
    {
        try _decodePrimitiveFieldDefault(field, as: Bool.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int.Type)
        throws(DecodingError) -> Int
    {
        try _decodePrimitiveFieldDefault(field, as: Int.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int8.Type)
        throws(DecodingError) -> Int8
    {
        try _decodePrimitiveFieldDefault(field, as: Int8.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int16.Type)
        throws(DecodingError) -> Int16
    {
        try _decodePrimitiveFieldDefault(field, as: Int16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int32.Type)
        throws(DecodingError) -> Int32
    {
        try _decodePrimitiveFieldDefault(field, as: Int32.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int64.Type)
        throws(DecodingError) -> Int64
    {
        try _decodePrimitiveFieldDefault(field, as: Int64.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int128.Type)
        throws(DecodingError) -> Int128
    {
        try _decodePrimitiveFieldDefault(field, as: Int128.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt.Type)
        throws(DecodingError) -> UInt
    {
        try _decodePrimitiveFieldDefault(field, as: UInt.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt8.Type)
        throws(DecodingError) -> UInt8
    {
        try _decodePrimitiveFieldDefault(field, as: UInt8.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt16.Type)
        throws(DecodingError) -> UInt16
    {
        try _decodePrimitiveFieldDefault(field, as: UInt16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt32.Type)
        throws(DecodingError) -> UInt32
    {
        try _decodePrimitiveFieldDefault(field, as: UInt32.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt64.Type)
        throws(DecodingError) -> UInt64
    {
        try _decodePrimitiveFieldDefault(field, as: UInt64.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt128.Type)
        throws(DecodingError) -> UInt128
    {
        try _decodePrimitiveFieldDefault(field, as: UInt128.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Float.Type)
        throws(DecodingError) -> Float
    {
        try _decodePrimitiveFieldDefault(field, as: Float.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Double.Type)
        throws(DecodingError) -> Double
    {
        try _decodePrimitiveFieldDefault(field, as: Double.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: CGFloat.Type)
        throws(DecodingError) -> CGFloat
    {
        try _decodePrimitiveFieldDefault(field, as: CGFloat.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Float16.Type)
        throws(DecodingError) -> Float16
    {
        try _decodePrimitiveFieldDefault(field, as: Float16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: String.Type)
        throws(DecodingError) -> String
    {
        try _decodePrimitiveFieldDefault(field, as: String.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Date.Type)
        throws(DecodingError) -> Date
    {
        try _decodePrimitiveFieldDefault(field, as: Date.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Data.Type)
        throws(DecodingError) -> Data
    {
        try _decodePrimitiveFieldDefault(field, as: Data.self)
    }

}

/// A field yielded by a `_RawKeyedDecodingContainer`, with a type-erased key.
@usableFromInline
package struct _RawDecodingField: ~Copyable, ~Escapable {
    @usableFromInline
    package let key: AnyCodingKey?

    @usableFromInline
    @_lifetime(immortal)
    package init(key: AnyCodingKey?) {
        self.key = key
    }
}

/// A keyed decoding container that yields type-erased keys.
///
/// `AnyKeyedDecodingContainer` stores its inner container through this
/// non-generic protocol instead of `any KeyedDecodingContainer<Key>`:
/// dispatching a method on a generic type through an existential
/// requires a generic-metadata lookup on every call, which dominates
/// small-object decoding. Key conversion happens in
/// `AnyKeyedDecodingContainer`, where `Key` is known statically.
@usableFromInline
package protocol _RawKeyedDecodingContainer: ~Escapable {
    var codingPath: CodingPath { get }

    @_lifetime(immortal)
    mutating func nextRawField() throws(DecodingError) -> _RawDecodingField?

    @_lifetime(self: copy self)
    mutating func skipRawField(_ field: consuming _RawDecodingField) throws(DecodingError)

    @_lifetime(self: copy self)
    mutating func decodeRawField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: consuming _RawDecodingField,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value where Value.DecodingContext == Context

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Bool.Type) throws(DecodingError) -> Bool

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int.Type) throws(DecodingError) -> Int

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int8.Type) throws(DecodingError) -> Int8

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int16.Type) throws(DecodingError)
        -> Int16

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int32.Type) throws(DecodingError)
        -> Int32

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int64.Type) throws(DecodingError)
        -> Int64

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int128.Type) throws(DecodingError)
        -> Int128

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt.Type) throws(DecodingError) -> UInt

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt8.Type) throws(DecodingError)
        -> UInt8

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt16.Type) throws(DecodingError)
        -> UInt16

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt32.Type) throws(DecodingError)
        -> UInt32

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt64.Type) throws(DecodingError)
        -> UInt64

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt128.Type) throws(DecodingError)
        -> UInt128

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Float.Type) throws(DecodingError)
        -> Float

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Double.Type) throws(DecodingError)
        -> Double

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: CGFloat.Type) throws(DecodingError)
        -> CGFloat

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Float16.Type) throws(DecodingError)
        -> Float16

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: String.Type) throws(DecodingError)
        -> String

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Date.Type) throws(DecodingError) -> Date

    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Data.Type) throws(DecodingError) -> Data
}

/// A type-erased keyed decoding container.
///
/// Returning `any KeyedDecodingContainer<Key> & ~Escapable` directly from
/// `Decoder.container(keyedBy:)` was tried and reverted. Making
/// `JSONKeyedDecodingContainer` generic over `Key` and returning it as an
/// existential regressed keyed decoding sharply (release benchmarks, p50,
/// two repetitions each, within ±3% of each other):
///
/// - `nestedRecords`: 38 µs → 112 µs (instructions 592K → 1774K)
/// - `nestedRecords convertFromSnakeCase` / `escapedKeys`: 42 / 43 µs → 116 / 117 µs
/// - `recordWithUnknownKeys`: 253 µs → 534 µs
/// - `OpenAPIDocument`: 91 ms → 122 ms
///
/// Unkeyed, dictionary, string and date decoding was unaffected (±2%).
/// The cost is not the dynamic type: keeping this wrapper behind the
/// existential (return type only) measured worse still (127 µs), and a
/// generic class dynamic type cannot conform to a `~Escapable` protocol.
/// Every `nextField` / `decodeField` call opens the generic existential
/// and pays the generic-metadata lookup, which returning the concrete
/// type avoids because these methods are `@inlinable` and dispatch only
/// through the non-generic `_RawKeyedDecodingContainer`. Do not remove
/// this type without a bulk-decode API that avoids per-field existential
/// dispatch, or accepting the regression above.
///
/// The encoding containers were tried the same way and reverted with
/// this change: a `consuming finish()` cannot be called on a
/// `~Copyable & ~Escapable` existential (the compiler rejects it as a
/// copy of a noncopyable value), so those containers would additionally
/// need `finish()` to become `mutating`.
public struct AnyKeyedDecodingContainer<Key: CodingKey>: KeyedDecodingContainer<Key>, ~Escapable {

    @inlinable
    @inline(always)
    public var codingPath: CodingPath {
        inner.codingPath
    }

    @usableFromInline
    var inner: any _RawKeyedDecodingContainer & ~Escapable

    @usableFromInline
    @_lifetime(copy container)
    package init(_ container: consuming any _RawKeyedDecodingContainer & ~Escapable) {
        self.inner = container
    }

    /// Converts a `KeyedDecodingField` into the type-erased form the inner
    /// container consumes, marking the public field as consumed first so a
    /// throw in the inner decode does not trap in `Token.deinit` (debug).
    @inlinable
    @inline(always)
    @_lifetime(immortal)
    func _rawField(from field: consuming KeyedDecodingField<Key>) -> _RawDecodingField {
        let rawKey = field.key.map { AnyCodingKey($0) }
        #if DEBUG
            field.consume()
        #endif
        return _RawDecodingField(key: rawKey)
    }

    @inlinable
    @inline(always)
    @_lifetime(immortal)
    public mutating func nextField() throws(DecodingError) -> KeyedDecodingField<Key>? {
        guard let raw = try inner.nextRawField() else { return nil }
        return KeyedDecodingField(key: raw.key.flatMap { $0.convert(to: Key.self) })
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func skipField(_ field: consuming KeyedDecodingField<Key>) throws(DecodingError) {
        try inner.skipRawField(_rawField(from: field))
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: consuming KeyedDecodingField<Key>,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context {
        try inner.decodeRawField(_rawField(from: field), as: type, with: &context)
    }

    // MARK: - primitive field overloads

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Bool.Type)
        throws(DecodingError) -> Bool
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int.Type)
        throws(DecodingError) -> Int
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int8.Type)
        throws(DecodingError) -> Int8
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int16.Type)
        throws(DecodingError) -> Int16
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int32.Type)
        throws(DecodingError) -> Int32
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int64.Type)
        throws(DecodingError) -> Int64
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Int128.Type)
        throws(DecodingError) -> Int128
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt.Type)
        throws(DecodingError) -> UInt
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt8.Type)
        throws(DecodingError) -> UInt8
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt16.Type)
        throws(DecodingError) -> UInt16
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt32.Type)
        throws(DecodingError) -> UInt32
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt64.Type)
        throws(DecodingError) -> UInt64
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: UInt128.Type)
        throws(DecodingError) -> UInt128
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Float.Type)
        throws(DecodingError) -> Float
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Double.Type)
        throws(DecodingError) -> Double
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: CGFloat.Type)
        throws(DecodingError) -> CGFloat
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Float16.Type)
        throws(DecodingError) -> Float16
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: String.Type)
        throws(DecodingError) -> String
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Date.Type)
        throws(DecodingError) -> Date
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming KeyedDecodingField<Key>, as type: Data.Type)
        throws(DecodingError) -> Data
    {
        try inner.decodeRawField(_rawField(from: field), as: type)
    }

}
