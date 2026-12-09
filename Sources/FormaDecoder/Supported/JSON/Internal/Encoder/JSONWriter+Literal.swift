#if SupportJSON
    extension JSONWriter {

        /// Writes the JSON literal `null`.
        @inlinable
        mutating func writeNull() {
            let literal: StaticString = "null"
            literal.withUTF8Buffer { utf8 in
                append(bytes: RawSpan(_unsafeBytes: UnsafeRawBufferPointer(utf8)))
            }
        }
    }
#endif
