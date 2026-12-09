public import struct Foundation::CGFloat
public import struct Foundation::Data
public import struct Foundation::Date

public protocol Encodable: ~Copyable {
    associatedtype EncodingContext: ~Copyable & ~Escapable = Void

    func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout EncodingContext,
    ) throws(EncodingError)
}

// MARK: -

public protocol Encoder: ~Copyable, ~Escapable {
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
}

// MARK: - primitive types
extension Bool: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension String: Encodable {
    @inline(always)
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
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Int8: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Int16: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Int32: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Int64: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Int128: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt8: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt16: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt32: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt64: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension UInt128: Encodable {
    @inline(always)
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
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Double: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension CGFloat: Encodable {
    @inline(always)
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}

extension Float16: Encodable {
    @inline(always)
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

    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout EncodingContext,
    ) throws(EncodingError) {
        try encoder.encode(self, with: &context)
    }
}

extension InlineArray: Encodable where Element: Encodable {
    public typealias EncodingContext = Element.EncodingContext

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

    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout EncodingContext,
    ) throws(EncodingError) {
        try encoder.encode(self, with: &context)
    }
}

extension KeyValuePairs: Encodable where Key: CodingKeyRepresentable, Value: Encodable {
    public typealias EncodingContext = Value.EncodingContext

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
    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.encode(self)
    }
}
