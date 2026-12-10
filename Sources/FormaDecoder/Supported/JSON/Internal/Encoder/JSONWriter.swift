#if SupportJSON

    @usableFromInline
    @frozen
    struct JSONWriter: ~Copyable, ~Escapable {

        @usableFromInline
        var buffer: UnsafeMutablePointer<JSONBuffer>

        /// A writer that shares `buffer` without taking ownership of it.
        @inlinable
        @_lifetime(immortal)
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
            set {
                buffer.pointee[index] = newValue
            }
        }

        @inlinable
        mutating func append(_ byte: UInt8) {
            buffer.pointee.append(byte)
        }

        /// Appends the bytes of `bytes` in order.
        @inlinable
        mutating func append(bytes: RawSpan) {
            buffer.pointee.append(bytes: bytes)
        }

        /// Makes room for at least `minimum` bytes, growing geometrically.
        @inlinable
        mutating func ensureCapacity(for minimum: Int) {
            buffer.pointee.ensureCapacity(for: minimum)
        }
    }
#endif
