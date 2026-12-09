#if SupportJSON
    public import struct Foundation::Data

    /// Owns the output bytes written by ``JSONWriter``.
    ///
    /// The buffer grows geometrically and hands its storage to `Data` without
    /// copying when it is finished.
    @usableFromInline
    @frozen
    struct JSONBuffer: ~Copyable, ~Escapable {
        @usableFromInline
        var base: UnsafeMutableRawPointer

        @usableFromInline
        var capacity: Int

        @usableFromInline
        var count: Int

        @inlinable
        init(capacity: Int = 64) {
            precondition(capacity > 0)
            self.base = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 1)
            self.capacity = capacity
            self.count = 0
        }

        @inlinable
        deinit {
            base.deallocate()
        }

        /// The written bytes as a UTF-8 string.
        @inlinable
        var string: String {
            guard count > 0 else { return "" }
            return String(decoding: UnsafeRawBufferPointer(start: base, count: count), as: UTF8.self)
        }

        /// Returns the written bytes as `Data` and gives up the storage.
        ///
        /// The storage is passed to `Data` without copying; `Data` frees it with
        /// the deallocator it is given.
        @inlinable
        consuming func finish() -> Data {
            let base = self.base
            let count = self.count

            discard self

            guard count > 0 else {
                base.deallocate()
                return Data()
            }

            return Data(
                bytesNoCopy: base,
                count: count,
                deallocator: .custom { pointer, _ in
                    pointer.deallocate()
                },
            )
        }

        @inlinable
        subscript(index: Int) -> UInt8 {
            get {
                base.load(fromByteOffset: index, as: UInt8.self)
            }
            set {
                base.storeBytes(of: newValue, toByteOffset: index, as: UInt8.self)
            }
        }

        @inlinable
        mutating func append(_ byte: UInt8) {
            ensureCapacity(for: count + 1)
            base.storeBytes(of: byte, toByteOffset: count, as: UInt8.self)
            count += 1
        }

        /// Appends the bytes of `bytes` in order.
        @inlinable
        mutating func append(bytes: RawSpan) {
            let byteCount = bytes.byteCount
            guard byteCount > 0 else { return }

            ensureCapacity(for: count + byteCount)

            let destination = base.advanced(by: count)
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

            let newBase = UnsafeMutableRawPointer.allocate(byteCount: newCapacity, alignment: 1)
            if count > 0 {
                newBase.copyMemory(from: base, byteCount: count)
            }
            base.deallocate()
            base = newBase
            capacity = newCapacity
        }
    }
#endif
