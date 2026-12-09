#if SupportJSON
    public import struct Foundation::Data

    /// Appends encoded JSON bytes to an owned buffer.
    ///
    /// The writer is the encoding counterpart of ``JSONReader``: it owns the
    /// output buffer and exposes one writing primitive per JSON value kind.
    /// Containers are responsible for punctuation such as commas and colons.
    ///
    /// The writer is noncopyable because it owns its buffer. ``finish()`` hands
    /// the buffer to `Data` without copying.
    @usableFromInline
    @frozen
    struct JSONWriter: ~Copyable, ~Escapable {
        @usableFromInline
        var buffer: UnsafeMutableRawPointer

        @usableFromInline
        var capacity: Int

        @usableFromInline
        var count: Int

        @inlinable
        init(capacity: Int = 64) {
            precondition(capacity > 0)
            self.buffer = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 1)
            self.capacity = capacity
            self.count = 0
        }

        deinit {
            buffer.deallocate()
        }

        /// The written bytes as a UTF-8 string.
        @inlinable
        var string: String {
            guard count > 0 else { return "" }
            return String(decoding: UnsafeRawBufferPointer(start: buffer, count: count), as: UTF8.self)
        }

        /// Returns the written bytes as `Data` and gives up the buffer.
        ///
        /// The buffer is passed to `Data` without copying; `Data` frees it with
        /// the deallocator it is given.
        @inlinable
        consuming func finish() -> Data {
            let buffer = self.buffer
            let count = self.count

            discard self

            guard count > 0 else {
                buffer.deallocate()
                return Data()
            }

            return Data(
                bytesNoCopy: buffer,
                count: count,
                deallocator: .custom { pointer, _ in
                    pointer.deallocate()
                },
            )
        }

        @inlinable
        subscript(index: Int) -> UInt8 {
            get {
                buffer.load(fromByteOffset: index, as: UInt8.self)
            }
            set {
                buffer.storeBytes(of: newValue, toByteOffset: index, as: UInt8.self)
            }
        }

        @inlinable
        mutating func append(_ byte: UInt8) {
            ensureCapacity(for: count + 1)
            buffer.storeBytes(of: byte, toByteOffset: count, as: UInt8.self)
            count += 1
        }

        /// Appends the bytes of `bytes` in order.
        @inlinable
        mutating func append(bytes: RawSpan) {
            let byteCount = bytes.byteCount
            guard byteCount > 0 else { return }

            ensureCapacity(for: count + byteCount)

            let destination = buffer.advanced(by: count)
            bytes.withUnsafeBytes { source in
                if let baseAddress = source.baseAddress {
                    destination.copyMemory(from: baseAddress, byteCount: byteCount)
                }
            }
            count += byteCount
        }

        /// Makes room for at least `minimum` bytes, growing geometrically.
        @inlinable
        mutating func ensureCapacity(for minimum: Int) {
            guard minimum > capacity else { return }

            var newCapacity = capacity
            while newCapacity < minimum {
                newCapacity *= 2
            }

            let newBuffer = UnsafeMutableRawPointer.allocate(byteCount: newCapacity, alignment: 1)
            if count > 0 {
                newBuffer.copyMemory(from: buffer, byteCount: count)
            }
            buffer.deallocate()
            buffer = newBuffer
            capacity = newCapacity
        }
    }
#endif
