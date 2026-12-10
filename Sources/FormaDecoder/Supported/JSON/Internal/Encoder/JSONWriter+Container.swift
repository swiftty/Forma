#if SupportJSON
    extension JSONWriter {

        /// Writes the opening bracket of a JSON array.
        @inlinable
        mutating func writeArrayBeginning() {
            append(._leftBracket)
        }

        /// Writes the separator between JSON container elements.
        @inlinable
        mutating func writeComma() {
            append(._comma)
        }

        /// Writes the closing bracket of a JSON array.
        @inlinable
        mutating func writeArrayEnd() {
            append(._rightBracket)
        }

        /// Writes the opening brace of a JSON object.
        @inlinable
        mutating func writeObjectBeginning() {
            append(._leftBrace)
        }

        /// Writes the key/value separator of a JSON object.
        @inlinable
        mutating func writeColon() {
            append(._colon)
        }

        /// Writes the closing brace of a JSON object.
        @inlinable
        mutating func writeObjectEnd() {
            append(._rightBrace)
        }
    }
#endif
