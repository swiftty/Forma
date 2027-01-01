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

    @_lifetime(self: copy self)
    mutating func container<Key: CodingKey>(
        keyedBy type: Key.Type,
        body: (inout AnyKeyedEncodingContainer<Key>) throws(EncodingError) -> Void,
    ) throws(EncodingError)

    @_lifetime(self: copy self)
    mutating func container(
        body: (inout AnyUnkeyedEncodingContainer) throws(EncodingError) -> Void
    ) throws(EncodingError)
}

// MARK: - KeyedEncodingContainer

/// A container of keyed values, such as the members of a JSON object.
///
/// Values are encoded from a pack of ``ContainerValueEncoder`` values, one per
/// key.
public protocol KeyedEncodingContainer<Key>: ~Escapable {
    associatedtype Key: CodingKey

    /// The location of the container in the document, from the root.
    var codingPath: CodingPath { get }

    @_lifetime(self: copy self)
    mutating func encode<Context: ~Copyable & ~Escapable, each T>(
        with context: inout Context,
        _ props: (repeat (key: Key, value: ContainerValueEncoder<each T, Context>)),
    ) throws(EncodingError)

    /// Encodes a single key/value pair.
    ///
    /// Swift cannot infer a single-element pack from a tuple literal, so the
    /// pack-based requirement above cannot be called with one property. This
    /// overload takes the element directly.
    @_lifetime(self: copy self)
    mutating func encode<Context: ~Copyable & ~Escapable, T>(
        with context: inout Context,
        _ prop: (key: Key, value: ContainerValueEncoder<T, Context>),
    ) throws(EncodingError)
}

extension KeyedEncodingContainer where Self: ~Escapable {

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func encode<each T>(
        _ props: (repeat (key: Key, value: ContainerValueEncoder<each T, Void>))
    ) throws(EncodingError) {
        var context: Void = ()
        try encode(with: &context, (repeat each props))
    }
}

/// A keyed encoding container that can encode one property at a time
/// through an encoder closure.
///
/// `AnyKeyedEncodingContainer` forwards single-property encodes through
/// this requirement: the operation is generic only over the context, not
/// over the encoded value's type, so the witness does not have to be
/// instantiated per value type.
@usableFromInline
package protocol SingleElementKeyedEncodingContainer<Key>: KeyedEncodingContainer, ~Escapable {

    /// Whether properties must be written in sorted key order.
    ///
    /// Sorted output needs the whole pack at once, so
    /// `AnyKeyedEncodingContainer` forwards the pack instead of encoding
    /// property by property.
    var isSortedKeys: Bool { get }

    @_lifetime(self: copy self)
    mutating func encodeElement<Context: ~Copyable & ~Escapable>(
        key: Key,
        encode: (inout any Encoder & ~Copyable & ~Escapable, inout Context) throws(EncodingError) -> Void,
        context: inout Context,
    ) throws(EncodingError)
}

/// A type-erased keyed encoding container.
public struct AnyKeyedEncodingContainer<Key: CodingKey>: KeyedEncodingContainer, ~Escapable {

    @inlinable
    @inline(always)
    public var codingPath: CodingPath {
        inner.codingPath
    }

    @usableFromInline
    var inner: any SingleElementKeyedEncodingContainer<Key> & ~Escapable

    @usableFromInline
    @_lifetime(copy container)
    package init(_ container: consuming any SingleElementKeyedEncodingContainer<Key> & ~Escapable) {
        self.inner = container
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func encode<Context: ~Copyable & ~Escapable, each T>(
        with context: inout Context,
        _ props: (repeat (key: Key, value: ContainerValueEncoder<each T, Context>)),
    ) throws(EncodingError) {
        if inner.isSortedKeys {
            // Sorted output needs the whole pack to reorder it.
            try inner.encode(with: &context, (repeat each props))
            return
        }
        // Forward one property at a time. Passing the whole pack across the
        // existential boundary forces the runtime to look up the tuple
        // metadata of the pack element on every call, which is measurable.
        repeat try inner.encodeElement(
            key: (each props).key,
            encode: (each props).value.encode,
            context: &context,
        )
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func encode<Context: ~Copyable & ~Escapable, T>(
        with context: inout Context,
        _ prop: (key: Key, value: ContainerValueEncoder<T, Context>),
    ) throws(EncodingError) {
        try inner.encodeElement(key: prop.key, encode: prop.value.encode, context: &context)
    }
}

// MARK: - UnkeyedEncodingContainer

/// A container of ordered values, such as the elements of a JSON array.
///
/// Values are encoded from a pack of ``ContainerValueEncoder`` values, one per
/// index.
public protocol UnkeyedEncodingContainer: ~Escapable {

    /// The location of the container in the document, from the root.
    var codingPath: CodingPath { get }

    @_lifetime(self: copy self)
    mutating func encode<Context: ~Copyable & ~Escapable, each T>(
        with context: inout Context,
        _ props: (repeat (index: Int, value: ContainerValueEncoder<each T, Context>)),
    ) throws(EncodingError)
}

extension UnkeyedEncodingContainer where Self: ~Escapable {

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func encode<each T>(
        _ props: (repeat (index: Int, value: ContainerValueEncoder<each T, Void>))
    ) throws(EncodingError) {
        var context: Void = ()
        try encode(with: &context, (repeat each props))
    }
}

/// A type-erased unkeyed encoding container.
public struct AnyUnkeyedEncodingContainer: UnkeyedEncodingContainer, ~Escapable {

    @inlinable
    @inline(always)
    public var codingPath: CodingPath {
        inner.codingPath
    }

    @usableFromInline
    var inner: any UnkeyedEncodingContainer & ~Escapable

    @usableFromInline
    @_lifetime(copy container)
    package init(_ container: consuming any UnkeyedEncodingContainer & ~Escapable) {
        self.inner = container
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func encode<Context: ~Copyable & ~Escapable, each T>(
        with context: inout Context,
        _ props: (repeat (index: Int, value: ContainerValueEncoder<each T, Context>)),
    ) throws(EncodingError) {
        try inner.encode(with: &context, (repeat each props))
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
