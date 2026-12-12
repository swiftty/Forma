#if SupportJSON
    private extension Source {
        func appendBytes(in subrange: Range<Cursor>, to buffer: inout [UInt8]) {
            extracting(unchecked: subrange).withUnsafeBytes {
                buffer.append(contentsOf: $0)
            }
        }
    }

    extension Source {

        /// Reads `count` hexadecimal digits starting at `cursor`.
        @usableFromInline
        func readHexValue(at cursor: Cursor, count: Int) throws(JSONError) -> UInt32 {
            var value: UInt32 = 0

            for offset in 0..<count {
                let digitCursor = cursor.incremented(by: offset)
                guard let digit = self[digitCursor]?._hexDigitValue else {
                    throw .brokenJSON(at: location(at: digitCursor))
                }
                value = (value << 4) | UInt32(digit)
            }

            return value
        }

        /// Returns the unescaped contents of a string-like token.
        @usableFromInline
        func string(of result: JSONReader.StringResult) throws(JSONError) -> String {
            switch result {
            case .range(let range, let hasEscapes):
                // Strings without escapes are already in their decoded form.
                if !hasEscapes {
                    return String(
                        decoding: UnsafeRawBufferPointer(rebasing: bytes[byteRange(for: range)]),
                        as: UTF8.self,
                    )
                }
                var bytes: [UInt8] = []
                bytes.reserveCapacity(range.byteCount)
                try _appendDecodedBytes(in: range, to: &bytes)
                return String(decoding: bytes, as: UTF8.self)

            case .ranges(let ranges):
                var bytes: [UInt8] = []
                bytes.reserveCapacity(
                    ranges.ranges.reduce(0) { $0 + $1.byteCount }
                )
                for range in ranges.ranges {
                    try _appendDecodedBytes(in: range, to: &bytes)
                }
                return String(decoding: bytes, as: UTF8.self)
            }
        }

        /// Appends the unescaped contents of `range` to `bytes`.
        private func _appendDecodedBytes(
            in range: Range<Cursor>,
            to bytes: inout [UInt8],
        ) throws(JSONError) {
            var cursor = range.lowerBound
            var runStart = cursor

            while cursor < range.upperBound {
                guard let byte = self[cursor] else {
                    throw .brokenJSON(at: location(at: cursor))
                }

                if byte != ._backSlash {
                    // Scan raw bytes: continuation bytes never equal the ASCII
                    // reverse solidus, so this is safe for multi-byte scalars.
                    cursor.increment()
                    continue
                }

                if runStart < cursor {
                    appendBytes(in: runStart..<cursor, to: &bytes)
                }

                cursor.increment()
                guard cursor < range.upperBound, let escaped = self[scalar: cursor] else {
                    throw .brokenJSON(at: location(at: cursor))
                }

                try _appendEscapeSequence(escaped, from: &cursor, in: range, to: &bytes)
                runStart = cursor
            }

            if runStart < cursor {
                appendBytes(in: runStart..<cursor, to: &bytes)
            }
        }

        /// Appends the unescaped form of an escape sequence to `bytes`.
        ///
        /// `cursor` points at the escaped character. It is advanced past the whole
        /// escape sequence.
        private func _appendEscapeSequence(
            _ escaped: Unicode.Scalar,
            from cursor: inout Cursor,
            in range: Range<Cursor>,
            to bytes: inout [UInt8],
        ) throws(JSONError) {
            switch escaped {
            case ._doubleQuote:
                bytes.append(._doubleQuote)
                cursor.increment(by: escaped.utf8.count)

            case ._singleQuote:
                bytes.append(._singleQuote)
                cursor.increment(by: escaped.utf8.count)

            case ._backSlash:
                bytes.append(._backSlash)
                cursor.increment(by: escaped.utf8.count)

            case ._slash:
                bytes.append(._slash)
                cursor.increment(by: escaped.utf8.count)

            case ._b:
                bytes.append(0x08)
                cursor.increment(by: escaped.utf8.count)

            case ._f:
                bytes.append(0x0C)
                cursor.increment(by: escaped.utf8.count)

            case ._n:
                bytes.append(._newline)
                cursor.increment(by: escaped.utf8.count)

            case ._r:
                bytes.append(._return)
                cursor.increment(by: escaped.utf8.count)

            case ._t:
                bytes.append(._tab)
                cursor.increment(by: escaped.utf8.count)

            case ._v:
                bytes.append(._verticalTab)
                cursor.increment(by: escaped.utf8.count)

            case ._0:
                bytes.append(0x00)
                cursor.increment(by: escaped.utf8.count)

            case ._x:
                cursor.increment(by: escaped.utf8.count)
                let scalarValue = try readHexValue(at: cursor, count: 2)
                _appendUnicodeScalar(scalarValue, to: &bytes)
                cursor.increment(by: 2)

            case ._u:
                cursor.increment(by: escaped.utf8.count)
                let codeUnitValue = try readHexValue(at: cursor, count: 4)
                cursor.increment(by: 4)

                if 0xD800...0xDBFF ~= codeUnitValue {
                    if cursor < range.upperBound,
                        self[scalar: cursor] == ._backSlash,
                        self[scalar: cursor, offset: 1] == ._u
                    {
                        let lowCursor = cursor.incremented(by: 2)
                        let lowValue = try readHexValue(at: lowCursor, count: 4)
                        if 0xDC00...0xDFFF ~= lowValue {
                            let scalarValue =
                                0x10000
                                + ((codeUnitValue - 0xD800) << 10)
                                + (lowValue - 0xDC00)
                            _appendUnicodeScalar(scalarValue, to: &bytes)
                            cursor = lowCursor.incremented(by: 4)
                            return
                        }
                    }

                    _appendReplacementCharacter(to: &bytes)
                } else if (0xDC00 as UInt32)...0xDFFF ~= codeUnitValue {
                    _appendReplacementCharacter(to: &bytes)
                } else {
                    _appendUnicodeScalar(codeUnitValue, to: &bytes)
                }

            default:
                // JSON5 allows any character to be escaped.
                _appendScalar(escaped, from: &cursor, to: &bytes)
            }
        }

        /// Appends the UTF-8 encoding of a Unicode scalar to `bytes`.
        private func _appendUnicodeScalar(_ value: UInt32, to bytes: inout [UInt8]) {
            guard let scalar = Unicode.Scalar(value) else {
                _appendReplacementCharacter(to: &bytes)
                return
            }
            bytes.append(contentsOf: scalar.utf8)
        }

        @inlinable
        @inline(always)
        func _appendReplacementCharacter(to bytes: inout [UInt8]) {
            bytes.append(contentsOf: Unicode.Scalar(0xFFFD)!.utf8)
        }

        /// Appends the UTF-8 bytes of the escaped character to `bytes`.
        @inlinable
        @inline(always)
        func _appendScalar(
            _ scalar: Unicode.Scalar,
            from cursor: inout Cursor,
            to bytes: inout [UInt8],
        ) {
            bytes.append(contentsOf: scalar.utf8)
            cursor.increment(by: scalar.utf8.count)
        }
    }
#endif
