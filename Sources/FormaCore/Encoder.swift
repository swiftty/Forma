public import struct Foundation::CGFloat
public import struct Foundation::Data
public import struct Foundation::Date

/// A type that can be encoded into a serialized representation.
///
/// This is Forma's `Encodable`, which is separate from the standard library's
/// `Encodable`. A conformance encodes itself to an encoder passed as
/// `inout some Encoder & ~Copyable & ~Escapable` and reports failures as
/// ``EncodingError``.
///
/// The `@Encodable` macro generates conformances for structures and
/// `RawRepresentable` types.
public protocol Encodable: ~Copyable {
    associatedtype EncodingContext: ~Copyable & ~Escapable = Void

    func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout EncodingContext,
    ) throws(EncodingError)
}

// MARK: -

/// A type that encodes values into a serialized representation.
///
/// Encoders are `~Copyable` and `~Escapable`: they may own or borrow their
/// storage. Every encoding method is `mutating` and advances the encoder.
public protocol Encoder: ~Copyable, ~Escapable {
    /// The location of the encoder in the document, from the root.
    var codingPath: CodingPath { get }

    @_lifetime(self: copy self)
    mutating func encode<T>(
        _ value: borrowing T,
        with context: inout T.EncodingContext,
    ) throws(EncodingError)
    where T: Encodable & ~Copyable

    @_lifetime(self: copy self)
    mutating func encode<Element>(
        _ value: [Element],
        with context: inout Element.EncodingContext,
    ) throws(EncodingError)
    where Element: Encodable

    @_lifetime(self: copy self)
    mutating func encode<let size: Int, Element>(
        _ value: InlineArray<size, Element>,
        with context: inout Element.EncodingContext,
    ) throws(EncodingError)
    where Element: Encodable

    @_lifetime(self: copy self)
    mutating func encode<Key, Value>(
        _ value: [Key: Value],
        with context: inout Value.EncodingContext,
    ) throws(EncodingError)
    where Key: CodingKeyRepresentable, Value: Encodable

    @_lifetime(self: copy self)
    mutating func encode<Key, Value>(
        _ value: KeyValuePairs<Key, Value>,
        with context: inout Value.EncodingContext,
    ) throws(EncodingError)
    where Key: CodingKeyRepresentable, Value: Encodable

    @_lifetime(self: copy self)
    mutating func encode(_ value: Bool) throws(EncodingError)

    @_lifetime(self: copy self)
    mutating func encode(_ value: Int) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: Int8) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: Int16) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: Int32) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: Int64) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: Int128) throws(EncodingError)

    @_lifetime(self: copy self)
    mutating func encode(_ value: UInt) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: UInt8) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: UInt16) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: UInt32) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: UInt64) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: UInt128) throws(EncodingError)

    @_lifetime(self: copy self)
    mutating func encode(_ value: Float) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: Double) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: CGFloat) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: Float16) throws(EncodingError)

    @_lifetime(self: copy self)
    mutating func encode(_ value: String) throws(EncodingError)

    @_lifetime(self: copy self)
    mutating func encodeNil() throws(EncodingError)

    @_lifetime(self: copy self)
    mutating func encode(_ value: Date) throws(EncodingError)
    @_lifetime(self: copy self)
    mutating func encode(_ value: Data) throws(EncodingError)

    @_lifetime(copy self)
    mutating func container<Key: CodingKey>(
        keyedBy type: Key.Type
    ) throws(EncodingError) -> AnyKeyedEncodingContainer<Key>

    @_lifetime(copy self)
    mutating func container() throws(EncodingError) -> AnyUnkeyedEncodingContainer
}

// MARK: - KeyedEncodingContainer

/// A container of keyed values, such as the members of a JSON object.
///
/// Encode one property at a time with ``encode(_:forKey:)`` (or the
/// `with:` form for values that carry an encoding context), then call
/// ``finish()``.
public protocol KeyedEncodingContainer<Key>: ~Copyable, ~Escapable {
    associatedtype Key: CodingKey

    /// The location of the container in the document, from the root.
    var codingPath: CodingPath { get }

    /// Encodes a single value for `key`, threading `context` through the
    /// value's encoding.
    @_lifetime(self: copy self)
    mutating func encode<Value: Encodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ value: borrowing Value,
        forKey key: Key,
        with context: inout Context,
    ) throws(EncodingError)
    where Value.EncodingContext == Context

    /// Writes the closing delimiter of the container.
    ///
    /// Call once, after every property has been encoded. Encoding into a
    /// finished container is not allowed.
    consuming func finish() throws(EncodingError)
}

extension KeyedEncodingContainer where Self: ~Copyable & ~Escapable {

    /// Encodes a single value for `key`, for values whose encoding context
    /// is `Void`.
    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func encode<Value: Encodable & ~Copyable>(
        _ value: borrowing Value,
        forKey key: Key,
    ) throws(EncodingError)
    where Value.EncodingContext == Void {
        var context: Void = ()
        try encode(value, forKey: key, with: &context)
    }

    /// Encodes a single value for `key` whose encoding context is `Void`,
    /// while another context is in scope.
    @inlinable
    @inline(always)
    @_disfavoredOverload
    @_lifetime(self: copy self)
    public mutating func encode<Value: Encodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ value: borrowing Value,
        forKey key: Key,
        with context: inout Context,
    ) throws(EncodingError)
    where Value.EncodingContext == Void {
        try encode(value, forKey: key)
    }

}

/// A type-erased keyed encoding container.
public struct AnyKeyedEncodingContainer<Key: CodingKey>: KeyedEncodingContainer, ~Copyable, ~Escapable {

    // A `~Copyable & ~Escapable` existential cannot be opened from a
    // borrowing getter, so the path is cached at initialization. A
    // container's coding path is its own location in the document and
    // does not change while it is encoded; `encode` only appends a
    // sub-path temporarily. Re-reading `inner.codingPath` after every
    // encode was measured to be a major slowdown, so the cache is not
    // refreshed.
    @inlinable
    @inline(always)
    public var codingPath: CodingPath {
        cachedCodingPath
    }

    @usableFromInline
    var inner: any KeyedEncodingContainer<Key> & ~Copyable & ~Escapable

    @usableFromInline
    var cachedCodingPath: CodingPath

    #if DEBUG

        @usableFromInline
        struct Token: ~Copyable, ~Escapable {
            // Debug-only trap: an unconditional `deinit` (and the `consume()`
            // call in `finish()` that suppresses it) makes the container
            // non-trivially destructible and measurably slows release
            // encoding, so the detection is compiled out of release builds.
            deinit {
                fatalError(
                    "AnyKeyedEncodingContainer was dropped without calling finish()."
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

    @usableFromInline
    @_lifetime(copy container)
    package init(_ container: consuming any KeyedEncodingContainer<Key> & ~Copyable & ~Escapable) {
        self.cachedCodingPath = container.codingPath
        self.inner = container
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func encode<Value: Encodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ value: borrowing Value,
        forKey key: Key,
        with context: inout Context,
    ) throws(EncodingError)
    where Value.EncodingContext == Context {
        try inner.encode(value, forKey: key, with: &context)
    }

    @inlinable
    @inline(always)
    public consuming func finish() throws(EncodingError) {
        // Consume the token first so a throw in `inner.finish()` does not
        // trap in `Token.deinit` (debug).
        #if DEBUG
            token.consume()
        #endif
        let inner = consume self.inner
        try inner.finish()
    }
}

// MARK: - UnkeyedEncodingContainer

/// A container of ordered values, such as the elements of a JSON array.
///
/// Encode one element at a time with ``encode(_:)`` (or the `with:` form
/// for values that carry an encoding context), then call ``finish()``.
public protocol UnkeyedEncodingContainer: ~Copyable, ~Escapable {

    /// The location of the container in the document, from the root.
    var codingPath: CodingPath { get }

    /// Encodes a single element, threading `context` through the value's
    /// encoding.
    @_lifetime(self: copy self)
    mutating func encode<Value: Encodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ value: borrowing Value,
        with context: inout Context,
    ) throws(EncodingError)
    where Value.EncodingContext == Context

    /// Encodes a `null` element.
    @_lifetime(self: copy self)
    mutating func encodeNil() throws(EncodingError)

    /// Writes the closing delimiter of the container.
    ///
    /// Call once, after every element has been encoded. Encoding into a
    /// finished container is not allowed.
    consuming func finish() throws(EncodingError)
}

extension UnkeyedEncodingContainer where Self: ~Copyable & ~Escapable {

    /// Encodes a single element, for values whose encoding context is
    /// `Void`.
    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func encode<Value: Encodable & ~Copyable>(
        _ value: borrowing Value
    ) throws(EncodingError)
    where Value.EncodingContext == Void {
        var context: Void = ()
        try encode(value, with: &context)
    }

    /// Encodes a single element whose encoding context is `Void`, while
    /// another context is in scope.
    @inlinable
    @inline(always)
    @_disfavoredOverload
    @_lifetime(self: copy self)
    public mutating func encode<Value: Encodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ value: borrowing Value,
        with context: inout Context,
    ) throws(EncodingError)
    where Value.EncodingContext == Void {
        try encode(value)
    }
}

/// A type-erased unkeyed encoding container.
public struct AnyUnkeyedEncodingContainer: UnkeyedEncodingContainer, ~Copyable, ~Escapable {

    // A `~Copyable & ~Escapable` existential cannot be opened from a
    // borrowing getter, so the path is cached at initialization. A
    // container's coding path is its own location in the document and
    // does not change while it is encoded; `encode` only appends a
    // sub-path temporarily. Re-reading `inner.codingPath` after every
    // encode was measured to be a major slowdown, so the cache is not
    // refreshed.
    @inlinable
    @inline(always)
    public var codingPath: CodingPath {
        cachedCodingPath
    }

    @usableFromInline
    var inner: any UnkeyedEncodingContainer & ~Copyable & ~Escapable

    @usableFromInline
    var cachedCodingPath: CodingPath

    #if DEBUG

        @usableFromInline
        struct Token: ~Copyable, ~Escapable {
            // Debug-only trap: an unconditional `deinit` (and the `consume()`
            // call in `finish()` that suppresses it) makes the container
            // non-trivially destructible and measurably slows release
            // encoding, so the detection is compiled out of release builds.
            deinit {
                fatalError(
                    "AnyUnkeyedEncodingContainer was dropped without calling finish()."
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

    @usableFromInline
    @_lifetime(copy container)
    package init(_ container: consuming any UnkeyedEncodingContainer & ~Copyable & ~Escapable) {
        self.cachedCodingPath = container.codingPath
        self.inner = container
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func encode<Value: Encodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ value: borrowing Value,
        with context: inout Context,
    ) throws(EncodingError)
    where Value.EncodingContext == Context {
        try inner.encode(value, with: &context)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func encodeNil() throws(EncodingError) {
        try inner.encodeNil()
    }

    @inlinable
    @inline(always)
    public consuming func finish() throws(EncodingError) {
        // Consume the token first so a throw in `inner.finish()` does not
        // trap in `Token.deinit` (debug).
        #if DEBUG
            token.consume()
        #endif
        let inner = consume self.inner
        try inner.finish()
    }
}

// MARK: - primitive types
extension Bool: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension String: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

// MARK: integer types

extension Int: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Int8: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Int16: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Int32: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Int64: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Int128: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt8: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt16: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt32: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt64: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt128: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

// MARK: floating point types

extension Float: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Double: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension CGFloat: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Float16: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

// MARK: optional

extension Optional: Encodable where Wrapped: Encodable {
    public typealias EncodingContext = Wrapped.EncodingContext

    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Wrapped.EncodingContext,
    ) throws(EncodingError) {
        switch self {
        case .none:
            try encoder.encodeNil()
        case .some(let wrapped):
            try encoder.encode(wrapped, with: &context)
        }
    }
}

// MARK: - array

extension Array: Encodable where Element: Encodable {
    public typealias EncodingContext = Element.EncodingContext

    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout EncodingContext,
    ) throws(EncodingError) {
        try encoder.encode(self, with: &context)
    }
}

extension InlineArray: Encodable where Element: Encodable {
    public typealias EncodingContext = Element.EncodingContext

    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout EncodingContext,
    ) throws(EncodingError) {
        try encoder.encode(self, with: &context)
    }
}

// MARK: dictionary

extension Dictionary: Encodable where Key: CodingKeyRepresentable, Value: Encodable {
    public typealias EncodingContext = Value.EncodingContext

    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout EncodingContext,
    ) throws(EncodingError) {
        try encoder.encode(self, with: &context)
    }
}

extension KeyValuePairs: Encodable where Key: CodingKeyRepresentable, Value: Encodable {
    public typealias EncodingContext = Value.EncodingContext

    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout EncodingContext,
    ) throws(EncodingError) {
        try encoder.encode(self, with: &context)
    }
}

// MARK: raw representable

extension RawRepresentable where Self: Encodable, RawValue: Encodable {
    public typealias EncodingContext = RawValue.EncodingContext

    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout RawValue.EncodingContext,
    ) throws(EncodingError) {
        try encoder.encode(rawValue, with: &context)
    }
}

// MARK: date

extension Date: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

// MARK: data

extension Data: Encodable {
    @inline(always)
    @inlinable
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}
