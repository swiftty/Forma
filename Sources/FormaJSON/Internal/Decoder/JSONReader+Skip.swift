#if SupportJSON
    import FormaCore

    extension JSONReader {
        /// Consumes one JSON value without producing it.
        ///
        /// This is used by keyed containers to walk over values that have not
        /// been requested yet. The value may be any JSON5 value, including nested
        /// objects and arrays. Containers are tracked with a bitmask (and an
        /// array only beyond 64 levels), so the nesting depth is limited by the
        /// input, not by the thread stack.
        @usableFromInline
        mutating func skipValue() throws(JSONError) {
            // Bit `depth` is set when the container at that depth is an array.
            var kinds: UInt64 = 0
            var overflowKinds: [Bool] = []
            var depth = 0
            var needsValue = true

            while true {
                if needsValue {
                    let ch = try consumeWhitespaceAndPeek()
                    switch ch {
                    case ._leftBrace:
                        try parseDictionaryBeginning()
                        if try expectDictionaryInfix(initial: true) {
                            if depth < 64 {
                                kinds &= ~(UInt64(1) << UInt64(depth))
                            } else {
                                overflowKinds.append(false)
                            }
                            depth += 1
                            try skipObjectKey()
                        } else {
                            needsValue = false
                        }

                    case ._leftBracket:
                        try parseArrayBeginning()
                        if try expectArrayInfix(initial: true) {
                            if depth < 64 {
                                kinds |= UInt64(1) << UInt64(depth)
                            } else {
                                overflowKinds.append(true)
                            }
                            depth += 1
                        } else {
                            needsValue = false
                        }

                    case ._doubleQuote, ._singleQuote:
                        try skipString(quote: ch)
                        needsValue = false

                    default:
                        try skipScalar()
                        needsValue = false
                    }
                } else {
                    guard depth > 0 else {
                        return
                    }

                    let isArray =
                        depth <= 64
                        ? kinds & (UInt64(1) << UInt64(depth - 1)) != 0
                        : overflowKinds[depth - 65]

                    if isArray {
                        if try expectArrayInfix(initial: false) {
                            needsValue = true
                        } else {
                            depth -= 1
                            if depth >= 64 {
                                overflowKinds.removeLast()
                            }
                        }
                    } else {
                        if try expectDictionaryInfix(initial: false) {
                            try skipObjectKey()
                            needsValue = true
                        } else {
                            depth -= 1
                            if depth >= 64 {
                                overflowKinds.removeLast()
                            }
                        }
                    }
                }
            }
        }

        private mutating func skipObjectKey() throws(JSONError) {
            let ch = try consumeWhitespaceAndPeek()
            if ch == ._doubleQuote || ch == ._singleQuote {
                try skipString(quote: ch)
            } else {
                _ = try parseIdentifierRange()
            }
            try expectDictionaryKeySeparator()
        }

        private mutating func skipString(quote: Unicode.Scalar) throws(JSONError) {
            cursor.increment(by: quote.utf8.count)
            let quoteByte = quote.isASCII ? UInt8(truncatingIfNeeded: quote.value) : nil

            while true {
                // Fast-forward over ordinary ASCII bytes; the scalar path only
                // handles the closing quote, escapes and non-ASCII.
                if let quoteByte {
                    cursor = source.scanStringContent(
                        from: cursor,
                        quote: quoteByte,
                        stoppingAtLineBreaks: false,
                    )
                }

                guard let ch = source[scalar: cursor] else {
                    return
                }
                if ch == quote {
                    cursor.increment(by: ch.utf8.count)
                    return
                }

                if ch == ._backSlash {
                    cursor.increment()
                    guard let escaped = source[scalar: cursor] else {
                        return
                    }
                    cursor.increment(by: escaped.utf8.count)
                } else {
                    cursor.increment(by: ch.utf8.count)
                }
            }
        }

        private mutating func skipScalar() throws(JSONError) {
            let start = cursor

            while !source.isTokenBoundary(at: cursor) {
                guard let scalar = source[scalar: cursor] else {
                    throw .brokenJSON(at: source.location(at: cursor))
                }
                cursor.increment(by: scalar.utf8.count)
            }

            guard cursor > start else {
                throw .brokenJSON(at: source.location(at: start))
            }
        }
    }
#endif
