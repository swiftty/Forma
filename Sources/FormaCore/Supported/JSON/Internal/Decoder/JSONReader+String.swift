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
            cursor = source.scanStringContent(from: cursor, quote: quoteByte, stoppingAtLineBreaks: true)

            guard source[cursor] == quoteByte else {
                cursor = start
                return nil
            }

            let contentEnd = cursor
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
