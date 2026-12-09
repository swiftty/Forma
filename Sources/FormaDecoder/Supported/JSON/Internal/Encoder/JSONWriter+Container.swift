#if SupportJSON
    extension JSONWriter {

        /// Writes the opening bracket of a JSON array.
        @inlinable
        mutating func writeArrayBeginning() {
            buffer.append(._leftBracket)
        }

        /// Writes the separator between JSON container elements.
        @inlinable
        mutating func writeComma() {
            buffer.append(._comma)
        }

        /// Writes the closing bracket of a JSON array.
        @inlinable
        mutating func writeArrayEnd() {
            buffer.append(._rightBracket)
        }

        /// Writes the opening brace of a JSON object.
        @inlinable
        mutating func writeObjectBeginning() {
            buffer.append(._leftBrace)
        }

        /// Writes the key/value separator of a JSON object.
        @inlinable
        mutating func writeColon() {
            buffer.append(._colon)
        }

        /// Writes the closing brace of a JSON object.
        @inlinable
        mutating func writeObjectEnd() {
            buffer.append(._rightBrace)
        }
    }
#endif
