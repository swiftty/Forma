#if SupportJSON
    extension JSONWriter {

        /// Writes `value` as a quoted JSON string.
        ///
        /// Double quotes, reverse solidus, and control characters are escaped;
        /// all other bytes are copied as UTF-8.
        @inlinable
        mutating func writeString(_ value: String) {
            buffer.append(._doubleQuote)

            var string = value
            string.withUTF8 { utf8 in
                var chunkStart = 0
                for index in 0..<utf8.count {
                    let byte = utf8[index]
                    guard byte < 0x20 || byte == ._doubleQuote || byte == ._backSlash else {
                        continue
                    }

                    append(utf8: utf8, from: chunkStart, to: index)
                    appendEscape(for: byte)
                    chunkStart = index + 1
                }
                append(utf8: utf8, from: chunkStart, to: utf8.count)
            }

            buffer.append(._doubleQuote)
        }

        /// Appends `utf8[start..<end]` without escaping.
        @inlinable
        mutating func append(utf8: UnsafeBufferPointer<UInt8>, from start: Int, to end: Int) {
            guard start < end else { return }
            let bytes = UnsafeRawBufferPointer(start: utf8.baseAddress! + start, count: end - start)
            buffer.append(bytes: RawSpan(_unsafeBytes: bytes))
        }

        /// Appends the escape sequence for `byte`.
        @inlinable
        mutating func appendEscape(for byte: UInt8) {
            switch byte {
            case ._doubleQuote:
                writeLiteral("\\\"")
            case ._backSlash:
                writeLiteral("\\\\")
            case 0x08:
                writeLiteral("\\b")
            case ._formFeed:
                writeLiteral("\\f")
            case ._newline:
                writeLiteral("\\n")
            case ._return:
                writeLiteral("\\r")
            case ._tab:
                writeLiteral("\\t")
            default:
                writeLiteral("\\u00")
                buffer.append(Self.hexDigit(byte >> 4))
                buffer.append(Self.hexDigit(byte & 0x0F))
            }
        }

        @inlinable
        @inline(always)
        static func hexDigit(_ value: UInt8) -> UInt8 {
            value < 10 ? ._0 + value : ._a + (value - 10)
        }
    }
#endif
