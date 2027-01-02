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
