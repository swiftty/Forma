import Foundation

#if canImport(Darwin)
    import Darwin

    @usableFromInline
    func memcmp(_ lhs: UnsafeRawPointer, _ rhs: UnsafeRawPointer, count: Int) -> Bool {
        Darwin::memcmp(lhs, rhs, count) == 0
    }
#elseif canImport(Glibc)
    import Glibc

    @usableFromInline
    func memcmp(_ lhs: UnsafeRawPointer, _ rhs: UnsafeRawPointer, count: Int) -> Bool {
        Glibc::memcmp(lhs, rhs, count) == 0
    }
#elseif canImport(Musl)
    import Musl

    @usableFromInline
    func memcmp(_ lhs: UnsafeRawPointer, _ rhs: UnsafeRawPointer, count: Int) -> Bool {
        Musl::memcmp(lhs, rhs, count) == 0
    }
#else
    @usableFromInline
    func memcmp(_ lhs: UnsafeRawPointer, _ rhs: UnsafeRawPointer, count: Int) -> Bool {
        for index in 0..<count {
            if lhs.advanced(by: index).load(as: UInt8.self) != rhs.advanced(by: index).load(as: UInt8.self) {
                return false
            }
        }
        return true
    }
#endif

extension Source {
    @inlinable
    @inline(always)
    public func withUnsafeBytes<R: ~Copyable, E: Error>(
        _ body: (UnsafeRawBufferPointer) throws(E) -> R
    ) throws(E) -> R {
        try body(bytes)
    }

    /// Whether `buffer` equals the UTF-8 encoding of `string`.
    @inlinable
    @inline(always)
    package func bytesEqual(_ buffer: UnsafeRawBufferPointer, _ string: String) -> Bool {
        let span = string.utf8Span
        let expected = span.span.bytes
        guard buffer.count == expected.byteCount else { return false }
        if expected.byteCount == 0 { return true }
        let base = buffer.bindMemory(to: UInt8.self).baseAddress!
        for index in 0..<expected.byteCount where base[index] != expected[index] {
            return false
        }
        return true
    }
}

// string window
extension Source {

    @inlinable
    @inline(__always)
    public func withTemporaryString<R, E: Error>(
        _ body: (consuming String) throws(E) -> R
    ) throws(E) -> R {
        return try bytes.withTemporaryString(isKnownUTF8: isKnownUTF8, body)
    }

    @inlinable
    @inline(__always)
    public func withTemporaryString<R, E: Error>(
        in bounds: Range<Cursor>,
        _ body: (consuming String) throws(E) -> R,
    ) throws(E) -> R {
        try extracting(unchecked: bounds).withTemporaryString(body)
    }

    @inlinable
    @inline(__always)
    public func withTemporaryString<R, E: Error>(
        in bounds: ClosedRange<Cursor>,
        _ body: (consuming String) throws(E) -> R,
    ) throws(E) -> R {
        try extracting(unchecked: bounds).withTemporaryString(body)
    }
}

extension UnsafeRawBufferPointer {

    @usableFromInline
    @inline(__always)
    func withTemporaryString<R, E: Error>(
        isKnownUTF8: Bool,
        _ body: (consuming String) throws(E) -> R,
    ) throws(E) -> R {
        let span = RawSpan(_unsafeBytes: self)
        if isKnownUTF8 {
            let utf8 = UTF8Span(unchecked: .init(_bytes: span), isKnownASCII: false)
            return try utf8.withTemporaryString(body)
        } else {
            do {
                let utf8 = try UTF8Span(validating: .init(_bytes: span))
                return try utf8.withTemporaryString(body)
            } catch {
                fatalError()
            }
        }
    }
}

extension UTF8Span {

    @usableFromInline
    @inline(__always)
    func withTemporaryString<R, E: Error>(
        _ body: (consuming String) throws(E) -> R
    ) throws(E) -> R {
        try withUnsafeBytes { spanBuffer throws(E) in
            let string = String(unsafeUninitializedCapacity: count) { buffer in
                let dst = UnsafeMutableRawBufferPointer(buffer)
                dst.copyMemory(from: spanBuffer)
                return count
            }

            return try body(string)
        }
    }
}
