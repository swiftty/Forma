#if SupportJSON
    extension Range<Cursor> {
        @inlinable
        @inline(always)
        var byteCount: Int { upperBound.distance(to: lowerBound) }
    }

    extension JSONReader {
        @usableFromInline
        enum StringResult {
            case range(Range<Cursor>, hasEscapes: Bool)
            case ranges(RangeSet<Cursor>)
        }

        @usableFromInline
        mutating func parseStringRange() throws(JSONError) -> StringResult {
            let start = cursor
            do throws(JSONError) {
                guard let ch = source[scalar: cursor] else {
                    throw .brokenJSON(at: source.location(at: cursor))
                }

                switch ch {
                case ._doubleQuote, ._singleQuote:
                    return try parseStringRange(quote: ch)

                default:
                    throw .invalidType(at: source.location(at: cursor))
                }
            } catch {
                cursor = start
                throw error
            }
        }

        @inlinable
        @inline(always)
        mutating func parseStringRange(quote: Unicode.Scalar) throws(JSONError) -> StringResult {
            let start = cursor
            cursor.increment(by: quote.utf8.count)
            return try _parseString(quoteSign: quote, start: start)
        }
    }

    extension JSONReader {

        @usableFromInline
        mutating func parseIdentifierRange() throws(JSONError) -> StringResult {
            let start = cursor
            do throws(JSONError) {
                var hasEscapes: Bool
                do {
                    guard let ch = source[scalar: cursor] else {
                        throw .brokenJSON(at: source.location(at: cursor))
                    }
                    hasEscapes = ch == ._backSlash
                    guard try _consumeIdentifierStart(ch) else {
                        throw .brokenJSON(at: source.location(at: cursor))
                    }
                }

                while let ch = source[scalar: cursor] {
                    if ch == ._backSlash {
                        hasEscapes = true
                    }
                    guard try _consumeIdentifierPart(ch) else {
                        break
                    }
                }

                if !source.isTokenBoundary(at: cursor) {
                    throw .brokenJSON(at: source.location(at: cursor))
                }

                return .range(start..<cursor, hasEscapes: hasEscapes)

            } catch {
                cursor = start
                throw error
            }
        }

        private mutating func _consumeIdentifierStart(_ ch: Unicode.Scalar, initial: Bool = true) throws(JSONError)
            -> Bool
        {
            if ch == ._dollar {
                cursor.increment(by: ch.utf8.count)
                return true
            }
            if ch == ._underscore {
                cursor.increment(by: ch.utf8.count)
                return true
            }
            if ch == ._backSlash, source[scalar: cursor, offset: 1] == ._u {
                cursor.increment(by: ch.utf8.count + 1)
                guard let value = Unicode.Scalar(try source.readHexValue(at: cursor, count: 4)) else {
                    throw .brokenJSON(at: source.location(at: cursor))
                }
                if _fastPath(!initial) {
                    let tmp = cursor
                    guard try _consumeIdentifierPart(value) else {
                        return false
                    }
                    cursor = tmp.incremented(by: 4)
                } else {
                    let tmp = cursor
                    guard try _consumeIdentifierStart(value) else {
                        return false
                    }
                    cursor = tmp.incremented(by: 4)
                }
                return true
            }

            switch ch.properties.generalCategory {
            case .uppercaseLetter,
                .lowercaseLetter,
                .titlecaseLetter,
                .modifierLetter,
                .otherLetter,
                .letterNumber:
                cursor.increment(by: ch.utf8.count)
                return true

            default:
                return false
            }
        }

        private mutating func _consumeIdentifierPart(_ ch: Unicode.Scalar) throws(JSONError) -> Bool {
            if try _consumeIdentifierStart(ch, initial: false) {
                return true
            }
            if ch == ._zeroWidthJoiner || ch == ._zeroWidthNonJoiner {
                cursor.increment(by: ch.utf8.count)
                return true
            }

            switch ch.properties.generalCategory {
            case .nonspacingMark,
                .spacingMark,
                .decimalNumber,
                .connectorPunctuation:
                cursor.increment(by: ch.utf8.count)
                return true

            default:
                return false
            }
        }
    }

    extension JSONReader {
        @usableFromInline
        mutating func _parseString(quoteSign: Unicode.Scalar, start: Cursor) throws(JSONError) -> StringResult {
            // Strings without line continuations stay a single range. Only
            // allocate the piece list once a continuation actually splits it.
            var ranges: [Range<Cursor>]?
            var hasEscapes = false
            var open = cursor
            let quoteByte = quoteSign.isASCII ? UInt8(truncatingIfNeeded: quoteSign.value) : nil

            while true {
                // Fast-forward over ordinary ASCII bytes. The scalar path below
                // only has to run for quotes, escapes, line breaks and non-ASCII.
                if let quoteByte {
                    cursor = source.scanStringContent(
                        from: cursor,
                        quote: quoteByte,
                        stoppingAtLineBreaks: true,
                    )
                }

                guard let scalar = source[scalar: cursor] else {
                    break
                }
                if scalar == quoteSign {
                    let content = open..<cursor
                    cursor.increment(by: scalar.utf8.count)

                    if !source.isTokenBoundary(at: cursor) {
                        throw .brokenJSON(at: source.location(at: cursor))
                    }

                    if var ranges {
                        ranges.append(content)
                        return .ranges(.init(ranges))
                    }
                    return .range(content, hasEscapes: hasEscapes)
                }

                if scalar == ._backSlash {
                    hasEscapes = true
                    let escapeStart = cursor
                    cursor.increment(by: scalar.utf8.count)

                    guard let escaped = source[scalar: cursor] else {
                        throw .brokenJSON(at: source.location(at: start))
                    }

                    let continuationLength = source.lengthForLineTerminator(escaped, at: cursor) ?? 0
                    if continuationLength > 0 {
                        cursor.increment(by: continuationLength)
                        if ranges == nil {
                            ranges = []
                        }
                        ranges?.append(open..<escapeStart)
                        open = cursor
                    } else {
                        try _consumeEscapeSequence(escaped)
                    }
                    continue
                }

                // A line feed or carriage return must be escaped in a string.
                // JSON5 additionally allows unescaped U+2028 and U+2029.
                if scalar == ._newline || scalar == ._return {
                    throw .brokenJSON(at: source.location(at: cursor))
                }

                cursor.increment(by: scalar.utf8.count)
            }

            throw .brokenJSON(at: source.location(at: start))
        }

        /// Consumes an escape sequence after a reverse solidus.
        ///
        /// The cursor must point at the character following the reverse solidus.
        /// The escape sequence is left in the source; this method only validates
        /// it and advances the cursor past it.
        private mutating func _consumeEscapeSequence(_ escaped: Unicode.Scalar) throws(JSONError) {
            switch escaped {
            case ._x:
                cursor.increment(by: escaped.utf8.count)
                try _consumeHexEscape(digitCount: 2)

            case ._u:
                cursor.increment(by: escaped.utf8.count)
                try _consumeHexEscape(digitCount: 4)

            case ._0:
                // A decimal digit must not follow a reverse solidus followed by a zero.
                let next = cursor.incremented()
                if let nextScalar = source[scalar: next], Unicode.Scalar._asciiNumbers.contains(nextScalar) {
                    throw .brokenJSON(at: source.location(at: next))
                }
                cursor.increment(by: escaped.utf8.count)

            case ._1 ... ._9:
                throw .brokenJSON(at: source.location(at: cursor))

            default:
                // Any other character may be escaped.
                cursor.increment(by: escaped.utf8.count)
            }
        }

        /// Consumes `\x` or `\u` followed by the given number of hexadecimal digits.
        ///
        /// The cursor must point at the `x` or `u`.
        private mutating func _consumeHexEscape(digitCount: Int) throws(JSONError) {
            for offset in 0..<digitCount {
                let target = cursor.incremented(by: offset)
                guard source[target]?._hexDigitValue != nil else {
                    throw .brokenJSON(at: source.location(at: target))
                }
            }
            cursor.increment(by: digitCount)
        }
    }

    extension JSONReader {

        @usableFromInline
        mutating func parseStringOrIdentifierValue() throws(JSONError) -> String {
            guard let ch = source[scalar: cursor] else {
                throw .brokenJSON(at: source.location(at: cursor))
            }

            switch ch {
            case ._doubleQuote, ._singleQuote:
                return try parseStringValue(quote: ch)

            default:
                return try parseIdentifierValue()
            }
        }

        /// Parses a quoted or identifier key without materializing it as `String`.
        @usableFromInline
        mutating func parseStringOrIdentifierRange() throws(JSONError) -> StringResult {
            guard let ch = source[scalar: cursor] else {
                throw .brokenJSON(at: source.location(at: cursor))
            }

            switch ch {
            case ._doubleQuote, ._singleQuote:
                return try parseStringRange(quote: ch)

            default:
                return try parseIdentifierRange()
            }
        }

        /// Parses a quoted key and decodes its contents into `buffer` in a
        /// single pass.
        ///
        /// Returns the number of decoded bytes, or `nil` when the key is not a
        /// quoted string, contains an invalid escape, a line break or a line
        /// continuation, or does not fit in `buffer`. The cursor is restored on
        /// `nil`, so the caller can fall back to
        /// ``parseStringOrIdentifierRange()``, which reports errors and
        /// handles unquoted keys and arbitrarily long keys.
        @usableFromInline
        mutating func parseKeyBytes(into buffer: UnsafeMutableRawBufferPointer) -> Int? {
            let start = cursor
            guard let quote = source[scalar: cursor], quote == ._doubleQuote || quote == ._singleQuote else {
                return nil
            }
            cursor.increment(by: quote.utf8.count)
            let quoteByte = UInt8(truncatingIfNeeded: quote.value)

            var count = 0
            // Fast path: scan ASCII bytes directly without scalar decoding
            while let byte = source[cursor], byte.isASCIIRange {
                if byte == quoteByte {
                    cursor.increment()
                    guard source.isTokenBoundary(at: cursor) else { return nil }
                    // Found closing quote with only ASCII content
                    return count
                }
                if byte == ._backSlash {
                    // Contains escape, fall through to general parser
                    break
                }
                if byte == ._newline || byte == ._return {
                    return nil  // Invalid in JSON
                }
                if count < buffer.count {
                    buffer[count] = byte
                    count += 1
                }
                cursor.increment()
            }

            // General path: reset and use original logic
            cursor = start
            guard let quote = source[scalar: cursor], quote == ._doubleQuote || quote == ._singleQuote else {
                return nil
            }
            cursor.increment(by: quote.utf8.count)

            var isComplete = false
            let end = Cursor(value: source.bytes.count)
            var localCount = 0

            while let byte = source[cursor] {
                if _fastPath(byte.isASCIIRange) {
                    if byte == quoteByte {
                        cursor.increment()
                        isComplete = source.isTokenBoundary(at: cursor)
                        break
                    }

                    // Unescaped line breaks are invalid; the general parser reports them.
                    if byte == ._newline || byte == ._return {
                        break
                    }

                    if byte == ._backSlash {
                        cursor.increment()
                        guard
                            let escaped = source[scalar: cursor],
                            (source.lengthForLineTerminator(escaped, at: cursor) ?? 0) == 0,
                            let value = try? source._decodedEscapeScalar(escaped, from: &cursor, in: cursor..<end)
                        else {
                            break
                        }
                        if _fastPath(value < 0x80) {
                            guard localCount < buffer.count else {
                                cursor = start
                                return nil
                            }
                            buffer[localCount] = UInt8(value)
                            localCount += 1
                        } else {
                            let decoded = Unicode.Scalar(value) ?? Unicode.Scalar(0xFFFD)!
                            guard localCount + decoded.utf8.count <= buffer.count else {
                                cursor = start
                                return nil
                            }
                            for byte in decoded.utf8 {
                                buffer[localCount] = byte
                                localCount += 1
                            }
                        }
                        continue
                    }

                    guard localCount < buffer.count else {
                        cursor = start
                        return nil
                    }
                    buffer[localCount] = byte
                    localCount += 1
                    cursor.increment()
                    continue
                }

                // Multi-byte UTF-8: copy the scalar's bytes.
                guard let scalar = source[scalar: cursor] else { break }
                guard localCount + scalar.utf8.count <= buffer.count else {
                    cursor = start
                    return nil
                }
                for byte in scalar.utf8 {
                    buffer[localCount] = byte
                    localCount += 1
                }
                cursor.increment(by: scalar.utf8.count)
            }

            guard isComplete else {
                cursor = start
                return nil
            }
            return localCount
        }

        /// Parses a string token and returns its unescaped value.
        @inlinable
        @inline(always)
        mutating func parseStringValue() throws(JSONError) -> String {
            try source.string(of: try parseStringRange())
        }

        /// Parses a string token and returns its unescaped value.
        @inlinable
        @inline(always)
        mutating func parseStringValue(quote: Unicode.Scalar) throws(JSONError) -> String {
            if let value = try parsePlainStringValue(quote: quote) {
                return value
            }
            return try source.string(of: try parseStringRange(quote: quote))
        }

        /// Parses a string that needs no unescaping.
        ///
        /// Returns `nil` (with the cursor restored) when the string contains an
        /// escape, a line break or a non-ASCII byte; the general parser handles
        /// those.
        @usableFromInline
        mutating func parsePlainStringValue(quote: Unicode.Scalar) throws(JSONError) -> String? {
            let start = cursor
            let quoteByte = UInt8(truncatingIfNeeded: quote.value)
            cursor.increment(by: quote.utf8.count)
            let contentStart = cursor

            // Fast path: scan ASCII bytes directly, avoiding scalar decoding overhead.
            // This is the common case for JSON string values (short identifiers, simple strings).
            var escFound = false
            while let byte = source[cursor], byte.isASCIIRange {
                if byte == quoteByte {
                    // Found closing quote with only ASCII content
                    let contentEnd = cursor
                    cursor.increment()
                    guard source.isTokenBoundary(at: cursor) else {
                        cursor = start
                        return nil
                    }
                    return String(
                        decoding: UnsafeRawBufferPointer(rebasing: source.bytes[contentStart.value..<contentEnd.value]),
                        as: UTF8.self,
                    )
                }
                if byte == ._backSlash {
                    escFound = true
                    break
                }
                if byte == ._newline || byte == ._return {
                    cursor = start
                    return nil
                }
                cursor.increment()
            }

            if escFound {
                // Contains escape, fall back to general parser
                cursor = start
                return nil
            }

            // General path: contains non-ASCII or other edge cases
            cursor = start
            cursor.increment(by: quote.utf8.count)

            // Use the existing scanStringContent for non-ASCII content
            let contentEnd = source.scanStringContent(from: cursor, quote: quoteByte, stoppingAtLineBreaks: true)

            guard source[cursor] == quoteByte else {
                cursor = start
                return nil
            }

            cursor.increment()
            guard source.isTokenBoundary(at: cursor) else {
                throw .brokenJSON(at: source.location(at: cursor))
            }
            return String(
                decoding: UnsafeRawBufferPointer(rebasing: source.bytes[contentStart.value..<contentEnd.value]),
                as: UTF8.self,
            )
        }

        /// Parses an identifier token and returns its unescaped value.
        @inlinable
        @inline(always)
        mutating func parseIdentifierValue() throws(JSONError) -> String {
            if let value = try parsePlainIdentifierValue() {
                return value
            }
            return try source.string(of: try parseIdentifierRange())
        }

        /// Parses an identifier made only of ASCII characters.
        ///
        /// Returns `nil` (with the cursor restored) when the identifier
        /// contains an escape, a non-ASCII character or is not followed by a
        /// token boundary; the general parser handles those.
        @usableFromInline
        mutating func parsePlainIdentifierValue() throws(JSONError) -> String? {
            let start = cursor
            guard let first = source[cursor], first.isASCIIIdentifierStart else {
                return nil
            }

            var end = cursor.incremented()
            while let byte = source[end], byte.isASCIIIdentifierPart {
                end.increment()
            }

            guard source.isTokenBoundary(at: end) else {
                return nil
            }

            let value = String(
                decoding: UnsafeRawBufferPointer(rebasing: source.bytes[start.value..<end.value]),
                as: UTF8.self,
            )
            cursor = end
            return value
        }
    }
#endif
