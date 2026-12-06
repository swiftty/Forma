import Foundation

extension Source {
    @inlinable
    @inline(always)
    public func withUnsafeBytes<R: ~Copyable, E: Error>(
        _ body: (UnsafeRawBufferPointer) throws(E) -> R
    ) throws(E) -> R {
        try bytes.withUnsafeBytes(body)
    }

    /// Whether the bytes in `subrange` equal `utf8`.
    @inlinable
    @inline(always)
    func bytesEqual(_ subrange: Range<Cursor>, _ utf8: String.UTF8View) -> Bool {
        let extracted = extracting(unchecked: subrange)
        return extracted.withUnsafeBytes { buffer in
            buffer.count == utf8.count && buffer.elementsEqual(utf8)
        }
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

extension RawSpan {

    @usableFromInline
    @inline(__always)
    func withTemporaryString<R, E: Error>(
        isKnownUTF8: Bool,
        _ body: (consuming String) throws(E) -> R,
    ) throws(E) -> R {
        if isKnownUTF8 {
            let utf8 = UTF8Span(unchecked: .init(_bytes: self), isKnownASCII: false)
            return try utf8.withTemporaryString(body)
        } else {
            do {
                let utf8 = try UTF8Span(validating: .init(_bytes: self))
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
