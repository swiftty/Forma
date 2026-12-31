#if SupportJSON
    import FormaCore

    extension JSONWriter {

        @inlinable
        @inline(always)
        func writeLiteral(_ literal: StaticString) {
            literal.withUTF8Buffer { utf8 in
                append(bytes: RawSpan(_unsafeBytes: UnsafeRawBufferPointer(utf8)))
            }
        }

        /// Writes the JSON literal `null`.
        @inlinable
        func writeNull() {
            let literal: StaticString = "null"
            writeLiteral(literal)
        }

        /// Writes `value` as the JSON literal `true` or `false`.
        @inlinable
        func writeBool(_ value: Bool) {
            let literal: StaticString = value ? "true" : "false"
            writeLiteral(literal)
        }
    }
#endif
