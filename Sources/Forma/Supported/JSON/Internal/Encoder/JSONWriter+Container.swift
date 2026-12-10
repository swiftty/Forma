#if SupportJSON
    extension JSONWriter {

        /// Writes the separator that precedes the next element of a container.
        @inlinable
        mutating func writeElementSeparator(initial: Bool, prettyPrinted: Bool = false) {
            if initial {
                if prettyPrinted {
                    writeNewlineAndIndent()
                }
            } else {
                writeComma()
                if prettyPrinted {
                    writeNewlineAndIndent()
                }
            }
        }

        /// Writes the opening bracket of a JSON array.
        @inlinable
        mutating func writeArrayBeginning() {
            append(._leftBracket)
            depth += 1
        }

        /// Writes the separator between JSON container elements.
        @inlinable
        mutating func writeComma() {
            append(._comma)
        }

        /// Writes the closing bracket of a JSON array.
        @inlinable
        mutating func writeArrayEnd(hasElements: Bool = true, prettyPrinted: Bool = false) {
            depth -= 1
            if hasElements, prettyPrinted {
                writeNewlineAndIndent()
            }
            append(._rightBracket)
        }

        /// Writes the opening brace of a JSON object.
        @inlinable
        mutating func writeObjectBeginning() {
            append(._leftBrace)
            depth += 1
        }

        /// Writes the key/value separator of a JSON object.
        @inlinable
        mutating func writeColon(prettyPrinted: Bool = false) {
            append(._colon)
            if prettyPrinted {
                append(._sp)
            }
        }

        /// Writes the closing brace of a JSON object.
        @inlinable
        mutating func writeObjectEnd(hasElements: Bool = true, prettyPrinted: Bool = false) {
            depth -= 1
            if hasElements, prettyPrinted {
                writeNewlineAndIndent()
            }
            append(._rightBrace)
        }

        /// Writes a line break followed by the indentation of the current depth.
        @inlinable
        mutating func writeNewlineAndIndent() {
            append(._newline)
            var remaining = depth
            while remaining > 0 {
                append(._sp)
                append(._sp)
                remaining -= 1
            }
        }
    }
#endif
