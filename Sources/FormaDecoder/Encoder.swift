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
