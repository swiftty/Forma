#if SupportJSON
    public import struct Foundation::Data

    /// Owns the output bytes written by ``JSONWriter``.
    ///
    /// The buffer grows geometrically and hands its storage to `Data` without
    /// copying when it is finished.
    @usableFromInline
    @frozen
    struct JSONBuffer: ~Copyable {
        @usableFromInline
        var base: UnsafeMutableRawPointer

        @usableFromInline
        var capacity: Int

        @usableFromInline
        var count: Int

        /// The nesting depth of the container currently being written.
        @usableFromInline
        var depth: Int

        @inlinable
        init(capacity: Int = 64) {
            precondition(capacity > 0)
            self.base = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 1)
            self.capacity = capacity
            self.count = 0
            self.depth = 0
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

        // MARK: - String writing

        /// Appends one byte at the write position.
        ///
        /// The caller must have reserved capacity for it.
        @inlinable
        @inline(always)
        mutating func storeByte(_ byte: UInt8) {
            base.storeBytes(of: byte, toByteOffset: count, as: UInt8.self)
            count += 1
        }

        /// Appends `byteCount` bytes from `source` at the write position.
        @inlinable
        mutating func appendBytes(_ source: UnsafePointer<UInt8>, byteCount: Int) {
            guard byteCount > 0 else { return }
            ensureCapacity(for: count + byteCount)

            let destination = base + count
            if byteCount <= 16 {
                // Fixed-width loads and stores avoid a memcpy call for the
                // short spans produced by keys and numbers.
                let source = UnsafeRawPointer(source)
                var offset = 0
                var remaining = byteCount
                while remaining >= 8 {
                    destination.storeBytes(
                        of: source.loadUnaligned(fromByteOffset: offset, as: UInt64.self),
                        toByteOffset: offset,
                        as: UInt64.self,
                    )
                    offset += 8
                    remaining -= 8
                }
                if remaining >= 4 {
                    destination.storeBytes(
                        of: source.loadUnaligned(fromByteOffset: offset, as: UInt32.self),
                        toByteOffset: offset,
                        as: UInt32.self,
                    )
                    offset += 4
                    remaining -= 4
                }
                if remaining >= 2 {
                    destination.storeBytes(
                        of: source.loadUnaligned(fromByteOffset: offset, as: UInt16.self),
                        toByteOffset: offset,
                        as: UInt16.self,
                    )
                    offset += 2
                    remaining -= 2
                }
                if remaining == 1 {
                    destination.storeBytes(
                        of: source.load(fromByteOffset: offset, as: UInt8.self),
                        toByteOffset: offset,
                        as: UInt8.self,
                    )
                }
            } else {
                destination.copyMemory(from: source, byteCount: byteCount)
            }
            count += byteCount
        }

        /// Appends `utf8` between double quotes, escaping as JSON requires.
        @inlinable
        mutating func appendJSONString(_ utf8: UnsafeBufferPointer<UInt8>) {
            ensureCapacity(for: count + utf8.count + 2)
            storeByte(._doubleQuote)
            appendJSONStringContent(utf8)
            ensureCapacity(for: count + 1)
            storeByte(._doubleQuote)
        }

        /// Appends a JSON object member name (with the separator that precedes
        /// it) followed by a colon.
        @inlinable
        mutating func appendJSONKey(_ utf8: UnsafeBufferPointer<UInt8>, needsComma: Bool) {
            // Reserve for the worst case so the common path never grows the
            // buffer halfway through a key.
            ensureCapacity(for: count + utf8.count * 6 + 4)
            if needsComma {
                storeByte(._comma)
            }
            storeByte(._doubleQuote)
            appendJSONStringContent(utf8)
            storeByte(._doubleQuote)
            storeByte(._colon)
        }

        /// Fast path: check if utf8 contains any bytes that need JSON escaping.
        /// Returns true if the string is "safe" (no escaping needed).
        @inlinable
        func _utf8NeedsEscaping(_ utf8: UnsafeBufferPointer<UInt8>) -> Bool {
            // Quick check: if all bytes are >= 0x20 and not double quote or backslash, no escaping needed
            let source = utf8.baseAddress!
            for index in 0..<utf8.count {
                let byte = source[index]
                if byte < 0x20 || byte == ._doubleQuote || byte == ._backSlash {
                    return true
                }
            }
            return false
        }

        /// Appends `utf8` with quotes, slashes and control characters escaped.
        @inlinable
        mutating func appendJSONStringContent(_ utf8: UnsafeBufferPointer<UInt8>) {
            // Fast path: if no bytes need escaping, just copy bytes directly (no per-byte check)
            if !_utf8NeedsEscaping(utf8) {
                ensureCapacity(for: count + utf8.count + 2)
                storeByte(._doubleQuote)
                appendBytes(utf8.baseAddress!, byteCount: utf8.count)
                ensureCapacity(for: count + 1)
                storeByte(._doubleQuote)
                return
            }

            guard utf8.count > 0 else { return }
            let source = utf8.baseAddress!

            var chunkStart = 0
            for index in 0..<utf8.count {
                let byte = source[index]
                guard byte < 0x20 || byte == ._doubleQuote || byte == ._backSlash else {
                    continue
                }
                appendBytes(source + chunkStart, byteCount: index - chunkStart)
                appendEscape(byte)
                chunkStart = index + 1
            }
            appendBytes(source + chunkStart, byteCount: utf8.count - chunkStart)
        }

        /// Appends the escape sequence for `byte`.
        @inlinable
        mutating func appendEscape(_ byte: UInt8) {
            ensureCapacity(for: count + 6)
            storeByte(._backSlash)
            switch byte {
            case ._doubleQuote:
                storeByte(._doubleQuote)
            case ._backSlash:
                storeByte(._backSlash)
            case 0x08:
                storeByte(0x62)  // b
            case ._formFeed:
                storeByte(0x66)  // f
            case ._newline:
                storeByte(0x6E)  // n
            case ._return:
                storeByte(0x72)  // r
            case ._tab:
                storeByte(0x74)  // t
            default:
                storeByte(0x75)  // u
                storeByte(._0)
                storeByte(._0)
                storeByte(Self.hexDigit(byte >> 4))
                storeByte(Self.hexDigit(byte & 0x0F))
            }
        }

        @inlinable
        @inline(always)
        static func hexDigit(_ value: UInt8) -> UInt8 {
            value < 10 ? ._0 + value : ._a + (value - 10)
        }
    }
#endif
