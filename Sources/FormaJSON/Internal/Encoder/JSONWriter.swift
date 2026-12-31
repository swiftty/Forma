#if SupportJSON
    import FormaCore

    @usableFromInline
    @frozen
    struct JSONWriter: ~Copyable {

        @usableFromInline
        let buffer: UnsafeMutablePointer<JSONBuffer>

        /// A writer that shares `buffer` without taking ownership of it.
        @inlinable
        init(borrowing buffer: UnsafeMutablePointer<JSONBuffer>) {
            self.buffer = buffer
        }

        /// The written bytes as a UTF-8 string.
        @inlinable
        var string: String {
            buffer.pointee.string
        }

        @inlinable
        var count: Int {
            buffer.pointee.count
        }

        @inlinable
        subscript(index: Int) -> UInt8 {
            get {
                buffer.pointee[index]
            }
            nonmutating set {
                buffer.pointee[index] = newValue
            }
        }

        @inlinable
        func append(_ byte: UInt8) {
            buffer.pointee.append(byte)
        }

        /// Appends the bytes of `bytes` in order.
        @inlinable
        func append(bytes: RawSpan) {
            buffer.pointee.append(bytes: bytes)
        }

        /// Appends `byteCount` bytes from `source`.
        @inlinable
        func appendBytes(_ source: UnsafePointer<UInt8>, byteCount: Int) {
            buffer.pointee.appendBytes(source, byteCount: byteCount)
        }

        /// Makes room for at least `minimum` bytes, growing geometrically.
        @inlinable
        func ensureCapacity(for minimum: Int) {
            buffer.pointee.ensureCapacity(for: minimum)
        }

    }
#endif
