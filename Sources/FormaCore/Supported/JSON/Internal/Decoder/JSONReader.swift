#if SupportJSON
    import Foundation

    @usableFromInline
    struct JSONReader: ~Escapable {

        @usableFromInline
        var source: Source

        @usableFromInline
        var cursor: Cursor

        @_lifetime(borrow string)
        init(string: borrowing String) {
            let bytes = string.utf8Span.span.bytes.withUnsafeBytes { $0 }
            self.init(source: Source(bytes: bytes, isKnownUTF8: true), cursor: .zero)
        }

        @_lifetime(borrow data)
        init(data: borrowing Data, isKnownUTF8: Bool) {
            let bytes = data.bytes.withUnsafeBytes { $0 }
            self.init(source: Source(bytes: bytes, isKnownUTF8: isKnownUTF8), cursor: .zero)
        }

        @usableFromInline
        @_lifetime(copy source)
        init(source: consuming Source, cursor: Cursor) {
            self.source = source
            self.cursor = cursor
        }

        @inlinable
        @inline(always)
        mutating func _consumeUnchecked() -> UInt8 {
            defer {
                cursor.increment()
            }

            return source[unchecked: cursor]
        }

        @inlinable
        @inline(always)
        func location(at other: Cursor? = nil) -> ErrorLocation {
            let loc = source.location(at: other ?? cursor)
            return .init(line: loc.line, column: loc.column)
        }
    }

    extension JSONReader {

        @inlinable
        mutating func consumeWhitespaceAndPeek() throws(JSONError) -> Unicode.Scalar {
            var start = cursor
            defer {
                cursor = start
            }
            func consumeEndToLineComment() throws(JSONError) {
                // A line comment runs to the next line terminator or EOF.
                start.increment(by: 2)

                while !source.isEOF(start) {
                    guard let scalar = source[scalar: start] else {
                        throw .brokenJSON(at: source.location(at: start))
                    }
                    let consumed = source.lengthForLineTerminator(scalar, at: start) ?? 0
                    // founds terminator
                    if consumed > 0 {
                        start.increment(by: consumed)
                        return
                    }
                    start.increment(by: scalar.utf8.count)
                }
            }
            func consumeEndToBlockComment() throws(JSONError) {
                // A block comment runs to the next `*/`.
                let commentStart = start
                start.increment(by: 2)
                while !source.isEOF(start) {
                    guard let scalar = source[scalar: start] else {
                        throw .brokenJSON(at: source.location(at: start))
                    }
                    if scalar == ._asterisk,
                        source[scalar: start, offset: 1] == ._slash
                    {
                        start.increment(by: 2)
                        return
                    }
                    start.increment(by: scalar.utf8.count)
                }
                throw .brokenJSON(at: source.location(at: commentStart))
            }
            func consumeCommentIfPresent() throws(JSONError) -> Bool {
                guard source[start] == ._slash else { return false }
                switch source[start, offset: 1] {
                case ._slash:
                    try consumeEndToLineComment()
                    return true

                case ._asterisk:
                    try consumeEndToBlockComment()
                    return true

                default:
                    return false
                }
            }

            while let firstByte = source[start] {
                // ASCII fast path: JSON whitespace and delimiters are single bytes,
                // so avoid decoding a scalar for every byte of whitespace.
                if firstByte.isASCIIRange {
                    if firstByte.isJSONWhitespace {
                        start.increment()
                        continue
                    }
                    if try consumeCommentIfPresent() {
                        continue
                    }
                    return UnicodeScalar(firstByte)
                }

                guard let scalar = source[scalar: start] else {
                    throw .brokenJSON(at: source.location(at: start))
                }
                if try consumeCommentIfPresent() {
                    continue
                }

                let whitespaceLength = source.lengthForWhitespace(scalar, at: start) ?? 0
                if whitespaceLength > 0 {
                    start.increment(by: whitespaceLength)
                    continue
                }

                return scalar
            }
            throw .unexpectedEndOfFile
        }
    }

    extension JSONReader {

        mutating func consumeExpectedString(_ str: StaticString, from start: Cursor) throws(JSONError) {
            let range = cursor..<cursor.incremented(by: str.utf8CodeUnitCount)
            let target = source.extracting(unchecked: range)
            let match = target.withUnsafeBytes { sourceBuffer in
                str.withUTF8Buffer { sourceBuffer.starts(with: $0) }
            }

            guard match else {
                throw .brokenJSON(at: source.location(at: start))
            }

            cursor.increment(by: str.utf8CodeUnitCount)

            if !source.isTokenBoundary(at: cursor) {
                throw .brokenJSON(at: source.location(at: cursor))
            }
        }
    }
#endif
