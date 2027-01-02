public import struct Foundation::CGFloat
public import struct Foundation::Data
public import struct Foundation::Date

// MARK: - UnkeyedDecodingContainer

/// An element yielded while iterating an unkeyed decoding container.
public struct UnkeyedDecodingField: ~Copyable, ~Escapable {
    /// The position of the element in the array, starting at 0.
    ///
    /// Stored rather than computed so that `switch field.index` borrows only
    /// the index storage instead of copying the noncopyable field.
    public let index: Int

    @usableFromInline
    @_lifetime(immortal)
    package init(index: Int) {
        self.index = index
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
                    "UnkeyedDecodingField was dropped without being passed to skipField or decodeField."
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

/// A container of ordered values, such as the elements of a JSON array.
///
/// Iterate the elements with ``nextField()``, decode them with
/// ``decodeField(_:as:)``, and skip the ones that are not needed with
/// ``skipField(_:)``.
public protocol UnkeyedDecodingContainer: ~Escapable {

    /// The location of the container in the document, from the root.
    var codingPath: CodingPath { get }

    /// Returns the coding path of the value at `index`: this container's
    /// `codingPath` with `index` appended.
    ///
    /// Use it to report errors for elements that were not decoded, such as
    /// passing the path of a missing required element as the `codingPath`
    /// of `Optional.orDataCorrupted(codingPath:debugDescription:)`.
    func codingPath(appending index: Int) -> CodingPath

    /// Returns the next element in the source, or `nil` when the container is
    /// exhausted.
    @_lifetime(immortal)
    mutating func nextField() throws(DecodingError) -> UnkeyedDecodingField?

    /// Skips the value of `field` without decoding it.
    @_lifetime(self: copy self)
    mutating func skipField(_ field: consuming UnkeyedDecodingField) throws(DecodingError)

    /// Decodes the value of `field` as `Value`.
    @_lifetime(self: copy self)
    mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: consuming UnkeyedDecodingField,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context

    /// Decodes the value of `field` as a primitive type.
    ///
    /// Non-generic overloads for the primitive types, so decoding them does
    /// not go through the generic `decodeField(_:as:with:)` witness, whose
    /// generic metadata lookup dominates small-array decoding. Containers
    /// that do not specialize these fall back to the generic form.
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Bool.Type) throws(DecodingError) -> Bool

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int.Type) throws(DecodingError) -> Int

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int8.Type) throws(DecodingError) -> Int8

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int16.Type) throws(DecodingError)
        -> Int16

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int32.Type) throws(DecodingError)
        -> Int32

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int64.Type) throws(DecodingError)
        -> Int64

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int128.Type) throws(DecodingError)
        -> Int128

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt.Type) throws(DecodingError) -> UInt

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt8.Type) throws(DecodingError)
        -> UInt8

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt16.Type) throws(DecodingError)
        -> UInt16

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt32.Type) throws(DecodingError)
        -> UInt32

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt64.Type) throws(DecodingError)
        -> UInt64

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt128.Type) throws(DecodingError)
        -> UInt128

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Float.Type) throws(DecodingError)
        -> Float

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Double.Type) throws(DecodingError)
        -> Double

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: CGFloat.Type) throws(DecodingError)
        -> CGFloat

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Float16.Type) throws(DecodingError)
        -> Float16

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: String.Type) throws(DecodingError)
        -> String

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Date.Type) throws(DecodingError) -> Date

    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Data.Type) throws(DecodingError) -> Data
}

extension UnkeyedDecodingContainer where Self: ~Escapable {

    @inlinable
    @inline(always)
    public func codingPath(appending index: Int) -> CodingPath {
        codingPath.appending(.index(index))
    }

    /// Decodes the value of `field` as `Value` for context-free types.
    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField<Value: Decodable & ~Copyable>(
        _ field: consuming UnkeyedDecodingField,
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
        _ field: consuming UnkeyedDecodingField,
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
        _ field: consuming UnkeyedDecodingField,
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
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Bool.Type) throws(DecodingError)
        -> Bool
    {
        try _decodePrimitiveFieldDefault(field, as: Bool.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int.Type) throws(DecodingError)
        -> Int
    {
        try _decodePrimitiveFieldDefault(field, as: Int.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int8.Type) throws(DecodingError)
        -> Int8
    {
        try _decodePrimitiveFieldDefault(field, as: Int8.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int16.Type) throws(DecodingError)
        -> Int16
    {
        try _decodePrimitiveFieldDefault(field, as: Int16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int32.Type) throws(DecodingError)
        -> Int32
    {
        try _decodePrimitiveFieldDefault(field, as: Int32.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int64.Type) throws(DecodingError)
        -> Int64
    {
        try _decodePrimitiveFieldDefault(field, as: Int64.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int128.Type)
        throws(DecodingError) -> Int128
    {
        try _decodePrimitiveFieldDefault(field, as: Int128.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt.Type) throws(DecodingError)
        -> UInt
    {
        try _decodePrimitiveFieldDefault(field, as: UInt.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt8.Type) throws(DecodingError)
        -> UInt8
    {
        try _decodePrimitiveFieldDefault(field, as: UInt8.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt16.Type)
        throws(DecodingError) -> UInt16
    {
        try _decodePrimitiveFieldDefault(field, as: UInt16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt32.Type)
        throws(DecodingError) -> UInt32
    {
        try _decodePrimitiveFieldDefault(field, as: UInt32.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt64.Type)
        throws(DecodingError) -> UInt64
    {
        try _decodePrimitiveFieldDefault(field, as: UInt64.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt128.Type)
        throws(DecodingError) -> UInt128
    {
        try _decodePrimitiveFieldDefault(field, as: UInt128.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Float.Type) throws(DecodingError)
        -> Float
    {
        try _decodePrimitiveFieldDefault(field, as: Float.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Double.Type)
        throws(DecodingError) -> Double
    {
        try _decodePrimitiveFieldDefault(field, as: Double.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: CGFloat.Type)
        throws(DecodingError) -> CGFloat
    {
        try _decodePrimitiveFieldDefault(field, as: CGFloat.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Float16.Type)
        throws(DecodingError) -> Float16
    {
        try _decodePrimitiveFieldDefault(field, as: Float16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: String.Type)
        throws(DecodingError) -> String
    {
        try _decodePrimitiveFieldDefault(field, as: String.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Date.Type) throws(DecodingError)
        -> Date
    {
        try _decodePrimitiveFieldDefault(field, as: Date.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Data.Type) throws(DecodingError)
        -> Data
    {
        try _decodePrimitiveFieldDefault(field, as: Data.self)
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
    @_lifetime(immortal)
    public mutating func nextField() throws(DecodingError) -> UnkeyedDecodingField? {
        try inner.nextField()
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func skipField(_ field: consuming UnkeyedDecodingField) throws(DecodingError) {
        try inner.skipField(field)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: consuming UnkeyedDecodingField,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context {
        try inner.decodeField(field, as: type, with: &context)
    }

    // MARK: - primitive field overloads

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Bool.Type) throws(DecodingError)
        -> Bool
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int.Type) throws(DecodingError)
        -> Int
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int8.Type) throws(DecodingError)
        -> Int8
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int16.Type) throws(DecodingError)
        -> Int16
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int32.Type) throws(DecodingError)
        -> Int32
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int64.Type) throws(DecodingError)
        -> Int64
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int128.Type)
        throws(DecodingError) -> Int128
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt.Type) throws(DecodingError)
        -> UInt
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt8.Type) throws(DecodingError)
        -> UInt8
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt16.Type)
        throws(DecodingError) -> UInt16
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt32.Type)
        throws(DecodingError) -> UInt32
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt64.Type)
        throws(DecodingError) -> UInt64
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt128.Type)
        throws(DecodingError) -> UInt128
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Float.Type) throws(DecodingError)
        -> Float
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Double.Type)
        throws(DecodingError) -> Double
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: CGFloat.Type)
        throws(DecodingError) -> CGFloat
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Float16.Type)
        throws(DecodingError) -> Float16
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: String.Type)
        throws(DecodingError) -> String
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Date.Type) throws(DecodingError)
        -> Date
    {
        try inner.decodeField(field, as: type)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Data.Type) throws(DecodingError)
        -> Data
    {
        try inner.decodeField(field, as: type)
    }

}
