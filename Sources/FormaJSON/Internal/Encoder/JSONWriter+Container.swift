#if SupportJSON
    import FormaCore

    extension JSONWriter {

        /// Writes the separator that precedes the next element of a container.
        @inlinable
        func writeElementSeparator(initial: Bool, prettyPrinted: Bool = false) {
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
        func writeArrayBeginning() {
            append(._leftBracket)
            buffer.pointee.depth += 1
        }

        /// Writes the separator between JSON container elements.
        @inlinable
        func writeComma() {
            append(._comma)
        }

        /// Writes the closing bracket of a JSON array.
        @inlinable
        func writeArrayEnd(hasElements: Bool = true, prettyPrinted: Bool = false) {
            buffer.pointee.depth -= 1
            if hasElements, prettyPrinted {
                writeNewlineAndIndent()
            }
            append(._rightBracket)
        }

        /// Writes the opening brace of a JSON object.
        @inlinable
        func writeObjectBeginning() {
            append(._leftBrace)
            buffer.pointee.depth += 1
        }

        /// Writes the key/value separator of a JSON object.
        @inlinable
        func writeColon(prettyPrinted: Bool = false) {
            append(._colon)
            if prettyPrinted {
                append(._sp)
            }
        }

        /// Writes the closing brace of a JSON object.
        @inlinable
        func writeObjectEnd(hasElements: Bool = true, prettyPrinted: Bool = false) {
            buffer.pointee.depth -= 1
            if hasElements, prettyPrinted {
                writeNewlineAndIndent()
            }
            append(._rightBrace)
        }

        /// Writes a line break followed by the indentation of the current depth.
        @inlinable
        func writeNewlineAndIndent() {
            append(._newline)
            var remaining = buffer.pointee.depth
            while remaining > 0 {
                append(._sp)
                append(._sp)
                remaining -= 1
            }
        }
    }
#endif
