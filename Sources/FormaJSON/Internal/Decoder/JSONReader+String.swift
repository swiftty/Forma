public import FormaCore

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
                    stoppingAtNonASCII: !source.isKnownUTF8,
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

    /// Parses a quoted ASCII-only key that needs no unescaping, returning
    /// the byte range of its contents and advancing past the closing quote.
    ///
    /// Restores the cursor and returns `nil` for escaped keys, non-ASCII
    /// bytes, unquoted identifiers and malformed keys, so the caller can
    /// fall back to ``parseKeyBytes(into:)``.
    @inlinable
    @inline(always)
    mutating func parsePlainASCIIKeyRange() -> Range<Int>? {
        let start = cursor
        let bytes = source.bytes
        let byteCount = bytes.count
        guard start.value + 1 < byteCount else { return nil }
        let base = bytes.bindMemory(to: UInt8.self).baseAddress!
        let quote = base[start.value]
        guard quote == ._doubleQuote || quote == ._singleQuote else { return nil }
        var index = start.value + 1
        while index < byteCount {
            let byte = base[index]
            if byte == quote {
                let end = Cursor(value: index + 1)
                guard source.isTokenBoundary(at: end) else {
                    cursor = start
                    return nil
                }
                cursor = end
                return (start.value + 1)..<index
            }
            if byte < 0x20 || byte >= 0x80 || byte == ._backSlash {
                cursor = start
                return nil
            }
            index += 1
        }
        cursor = start
        return nil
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
        guard let quote = source[cursor] else { return nil }
        let bytes = source.bytes
        let knownUTF8 = source.isKnownUTF8

        if quote != ._doubleQuote && quote != ._singleQuote {
            // JSON5 unquoted identifier: decode ASCII bytes directly.
            guard quote.isASCIIIdentifierStart else { return nil }
            let base = bytes.bindMemory(to: UInt8.self).baseAddress!
            let capacity = buffer.count
            let outBase = buffer.baseAddress!.assumingMemoryBound(to: UInt8.self)
            var index = start.value
            var count = 0
            while index < bytes.count {
                let byte = base[index]
                guard byte.isASCIIIdentifierPart else { break }
                guard count < capacity else {
                    cursor = start
                    return nil
                }
                outBase[count] = byte
                count += 1
                index += 1
            }
            cursor = Cursor(value: index)
            guard source.isTokenBoundary(at: cursor) else {
                cursor = start
                return nil
            }
            return count
        }

        let quoteByte = quote
        let base = bytes.bindMemory(to: UInt8.self).baseAddress!
        let byteCount = bytes.count
        let outBase = buffer.baseAddress!.assumingMemoryBound(to: UInt8.self)
        let capacity = buffer.count
        let end = Cursor(value: byteCount)
        var index = start.value + 1
        var count = 0

        while index < byteCount {
            let byte = base[index]
            if _fastPath(
                byte != quoteByte && byte != ._backSlash && byte != ._newline
                    && byte != ._return && (knownUTF8 || byte < 0x80))
            {
                guard count < capacity else {
                    cursor = start
                    return nil
                }
                outBase[count] = byte
                count += 1
                index += 1
                continue
            }

            if byte == quoteByte {
                index += 1
                cursor = Cursor(value: index)
                guard source.isTokenBoundary(at: cursor) else {
                    cursor = start
                    return nil
                }
                return count
            }

            if byte == ._backSlash {
                cursor = Cursor(value: index + 1)
                guard
                    let escaped = source[scalar: cursor],
                    (source.lengthForLineTerminator(escaped, at: cursor) ?? 0) == 0,
                    let value = try? source._decodedEscapeScalar(escaped, from: &cursor, in: cursor..<end)
                else {
                    cursor = start
                    return nil
                }
                if _fastPath(value < 0x80) {
                    guard count < capacity else {
                        cursor = start
                        return nil
                    }
                    outBase[count] = UInt8(value)
                    count += 1
                } else {
                    let decoded = Unicode.Scalar(value) ?? Unicode.Scalar(0xFFFD)!
                    guard count + decoded.utf8.count <= capacity else {
                        cursor = start
                        return nil
                    }
                    for encoded in decoded.utf8 {
                        outBase[count] = encoded
                        count += 1
                    }
                }
                index = cursor.value
                continue
            }

            cursor = start
            return nil
        }

        cursor = start
        return nil
    }

    /// Parses a string token and returns its unescaped value.
    @inlinable
    @inline(always)
    mutating func parseStringValue() throws(JSONError) -> String {
        if let quote = source[scalar: cursor],
            quote == ._doubleQuote || quote == ._singleQuote,
            let value = parseFastStringValue(quote: quote)
        {
            return value
        }
        return try source.string(of: try parseStringRange())
    }

    /// Parses a string token and returns its unescaped value.
    @inlinable
    @inline(always)
    mutating func parseStringValue(quote: Unicode.Scalar) throws(JSONError) -> String {
        if let value = parseFastStringValue(quote: quote) {
            return value
        }
        return try source.string(of: try parseStringRange(quote: quote))
    }

    /// Fast quoted-string decoder: scans once to find the closing quote,
    /// validating UTF-8 inline and recording escapes, then materializes the
    /// `String` with exact capacity.
    ///
    /// Returns `nil` (restoring the cursor) for line continuations, invalid
    /// escapes or other forms the general parser handles.
    @usableFromInline
    mutating func parseFastStringValue(quote: Unicode.Scalar) -> String? {
        let start = cursor
        let quoteByte = UInt8(truncatingIfNeeded: quote.value)
        let bytes = source.bytes
        guard start.value + 1 <= bytes.count, source[start] == quoteByte else { return nil }
        let base = bytes.bindMemory(to: UInt8.self).baseAddress!
        let count = bytes.count
        let contentOffset = start.value + 1
        let end = Cursor(value: count)

        // Plain strings: fast byte scan plus `String(decoding:as:)`.
        cursor.increment()
        let plainContentStart = cursor
        cursor = source.scanStringContent(
            from: cursor,
            quote: quoteByte,
            stoppingAtLineBreaks: true,
            stoppingAtNonASCII: !source.isKnownUTF8,
        )
        if source[cursor] == quoteByte {
            let plainContentEnd = cursor
            cursor.increment()
            guard source.isTokenBoundary(at: cursor) else {
                cursor = start
                return nil
            }
            return String(
                decoding: UnsafeRawBufferPointer(
                    rebasing: bytes[plainContentStart.value..<plainContentEnd.value]
                ),
                as: UTF8.self,
            )
        }

        // Escaped strings: the initial scan stopped at the first reverse
        // solidus (or at a byte that needs the general parser). Locate the
        // closing quote, then decode into exact-capacity String storage.
        guard source[cursor] == ._backSlash else {
            cursor = start
            return nil
        }
        var index = cursor.value

        while index < count {
            // `base[index]` is a reverse solidus here.
            index += 1
            guard index < count else {
                cursor = start
                return nil
            }
            let escaped = base[index]
            if escaped == ._newline || escaped == ._return {
                cursor = start
                return nil
            }
            if escaped >= 0x80,
                let scalar = source[scalar: Cursor(value: index)],
                (source.lengthForLineTerminator(scalar, at: Cursor(value: index)) ?? 0) > 0
            {
                cursor = start
                return nil
            }
            switch escaped {
            case ._u: index += 5
            case ._x: index += 3
            default: index += 1
            }
            guard index <= count else {
                cursor = start
                return nil
            }

            // Skip the ordinary bytes up to the next quote or escape.
            index =
                source.scanStringContent(
                    from: Cursor(value: index),
                    quote: quoteByte,
                    stoppingAtLineBreaks: true,
                    stoppingAtNonASCII: !source.isKnownUTF8,
                ).value
            guard index < count else {
                cursor = start
                return nil
            }
            let byte = base[index]
            if byte == quoteByte {
                let endCursor = Cursor(value: index + 1)
                guard source.isTokenBoundary(at: endCursor) else {
                    cursor = start
                    return nil
                }
                cursor = endCursor
                let decoded = decodeEscapedString(
                    from: contentOffset,
                    to: index,
                    base: base,
                    end: end,
                )
                if decoded == nil {
                    cursor = start
                }
                return decoded
            }
            if byte == ._backSlash {
                continue
            }

            cursor = start
            return nil
        }

        cursor = start
        return nil
    }

    /// Decodes an escaped string in `contentOffset..<contentEnd` into
    /// `String` storage with exact raw-length capacity.
    private func decodeEscapedString(
        from contentOffset: Int,
        to contentEnd: Int,
        base: UnsafePointer<UInt8>,
        end: Cursor,
    ) -> String? {
        let capacity = contentEnd - contentOffset
        var index = contentOffset
        var failed = false
        let value = String(unsafeUninitializedCapacity: capacity) { buffer -> Int in
            let outBase = UnsafeMutableRawPointer(buffer.baseAddress!)
            var out = 0
            while index < contentEnd {
                let byte = base[index]
                if byte != ._backSlash {
                    var run = index + 1
                    while run < contentEnd, base[run] != ._backSlash {
                        run += 1
                    }
                    let runLength = run - index
                    outBase.advanced(by: out).copyMemory(
                        from: UnsafeRawPointer(base.advanced(by: index)),
                        byteCount: runLength,
                    )
                    out += runLength
                    index = run
                    continue
                }

                // Fast path for the common one- and two-byte escapes. Only
                // non-ASCII escaped characters take the scalar decoder below.
                let escapeStart = index
                index += 1
                guard index < contentEnd else {
                    failed = true
                    return 0
                }
                let escapedByte = base[index]

                guard escapedByte < 0x80 else {
                    var cursor = Cursor(value: escapeStart + 1)
                    guard
                        let escaped = source[scalar: cursor],
                        (source.lengthForLineTerminator(escaped, at: cursor) ?? 0) == 0,
                        let scalarValue = try? source._decodedEscapeScalar(
                            escaped, from: &cursor, in: cursor..<end,
                        )
                    else {
                        failed = true
                        return 0
                    }
                    let scalar = Unicode.Scalar(scalarValue) ?? Unicode.Scalar(0xFFFD)!
                    guard out + scalar.utf8.count <= capacity else {
                        failed = true
                        return 0
                    }
                    for encoded in scalar.utf8 {
                        outBase.storeBytes(of: encoded, toByteOffset: out, as: UInt8.self)
                        out += 1
                    }
                    index = cursor.value
                    continue
                }

                let scalarValue: UInt32
                switch escapedByte {
                case ._doubleQuote:
                    scalarValue = 0x22
                    index += 1

                case ._singleQuote:
                    scalarValue = 0x27
                    index += 1

                case ._backSlash:
                    scalarValue = 0x5C
                    index += 1

                case ._slash:
                    scalarValue = 0x2F
                    index += 1

                case ._b:
                    scalarValue = 0x08
                    index += 1

                case ._f:
                    scalarValue = 0x0C
                    index += 1

                case ._n:
                    scalarValue = 0x0A
                    index += 1

                case ._r:
                    scalarValue = 0x0D
                    index += 1

                case ._lowercaseT:
                    scalarValue = 0x09
                    index += 1

                case ._v:
                    scalarValue = 0x0B
                    index += 1

                case ._0:
                    let next = index + 1
                    if next < contentEnd, base[next] >= ._0, base[next] <= ._9 {
                        failed = true
                        return 0
                    }
                    scalarValue = 0
                    index = next

                case ._1 ... ._9:
                    failed = true
                    return 0

                case ._x:
                    guard index + 2 < contentEnd,
                        let high = base[index + 1]._hexDigitValue,
                        let low = base[index + 2]._hexDigitValue
                    else {
                        failed = true
                        return 0
                    }
                    scalarValue = (UInt32(high) << 4) | UInt32(low)
                    index += 3

                case ._u:
                    guard index + 4 < contentEnd,
                        let h0 = base[index + 1]._hexDigitValue,
                        let h1 = base[index + 2]._hexDigitValue,
                        let h2 = base[index + 3]._hexDigitValue,
                        let h3 = base[index + 4]._hexDigitValue
                    else {
                        failed = true
                        return 0
                    }
                    let codeUnit =
                        (UInt32(h0) << 12) | (UInt32(h1) << 8) | (UInt32(h2) << 4) | UInt32(h3)
                    index += 5

                    if 0xD800...0xDBFF ~= codeUnit {
                        if index + 6 <= contentEnd,
                            base[index] == ._backSlash,
                            base[index + 1] == ._u,
                            let l0 = base[index + 2]._hexDigitValue,
                            let l1 = base[index + 3]._hexDigitValue,
                            let l2 = base[index + 4]._hexDigitValue,
                            let l3 = base[index + 5]._hexDigitValue
                        {
                            let lowUnit =
                                (UInt32(l0) << 12) | (UInt32(l1) << 8) | (UInt32(l2) << 4) | UInt32(l3)
                            if 0xDC00...0xDFFF ~= lowUnit {
                                scalarValue =
                                    0x10000 + ((codeUnit - 0xD800) << 10) + (lowUnit - 0xDC00)
                                index += 6
                            } else {
                                scalarValue = 0xFFFD
                            }
                        } else {
                            scalarValue = 0xFFFD
                        }
                    } else if 0xDC00...0xDFFF ~= codeUnit {
                        scalarValue = 0xFFFD
                    } else {
                        scalarValue = codeUnit
                    }

                default:
                    // JSON5 allows any ASCII character to be escaped.
                    scalarValue = UInt32(escapedByte)
                    index += 1
                }

                if scalarValue < 0x80 {
                    guard out < capacity else {
                        failed = true
                        return 0
                    }
                    outBase.storeBytes(of: UInt8(scalarValue), toByteOffset: out, as: UInt8.self)
                    out += 1
                } else if scalarValue < 0x800 {
                    guard out + 2 <= capacity else {
                        failed = true
                        return 0
                    }
                    outBase.storeBytes(
                        of: UInt8(0xC0 | (scalarValue >> 6)),
                        toByteOffset: out,
                        as: UInt8.self,
                    )
                    outBase.storeBytes(
                        of: UInt8(0x80 | (scalarValue & 0x3F)),
                        toByteOffset: out + 1,
                        as: UInt8.self,
                    )
                    out += 2
                } else if scalarValue < 0x10000 {
                    guard out + 3 <= capacity else {
                        failed = true
                        return 0
                    }
                    outBase.storeBytes(
                        of: UInt8(0xE0 | (scalarValue >> 12)),
                        toByteOffset: out,
                        as: UInt8.self,
                    )
                    outBase.storeBytes(
                        of: UInt8(0x80 | ((scalarValue >> 6) & 0x3F)),
                        toByteOffset: out + 1,
                        as: UInt8.self,
                    )
                    outBase.storeBytes(
                        of: UInt8(0x80 | (scalarValue & 0x3F)),
                        toByteOffset: out + 2,
                        as: UInt8.self,
                    )
                    out += 3
                } else {
                    guard out + 4 <= capacity else {
                        failed = true
                        return 0
                    }
                    outBase.storeBytes(
                        of: UInt8(0xF0 | (scalarValue >> 18)),
                        toByteOffset: out,
                        as: UInt8.self,
                    )
                    outBase.storeBytes(
                        of: UInt8(0x80 | ((scalarValue >> 12) & 0x3F)),
                        toByteOffset: out + 1,
                        as: UInt8.self,
                    )
                    outBase.storeBytes(
                        of: UInt8(0x80 | ((scalarValue >> 6) & 0x3F)),
                        toByteOffset: out + 2,
                        as: UInt8.self,
                    )
                    outBase.storeBytes(
                        of: UInt8(0x80 | (scalarValue & 0x3F)),
                        toByteOffset: out + 3,
                        as: UInt8.self,
                    )
                    out += 4
                }
            }
            return out
        }
        return failed ? nil : value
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
