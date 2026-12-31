#if SupportJSON
    import FormaCore

    extension JSONWriter {

        /// Writes `value` as a quoted JSON string.
        ///
        /// Double quotes, reverse solidus, and control characters are escaped;
        /// all other bytes are copied as UTF-8.
        @inlinable
        func writeString(_ value: String) {
            var string = value
            string.withUTF8 { utf8 in
                buffer.pointee.appendJSONString(utf8)
            }
        }

        /// Writes a JSON object member name (and separator) followed by a
        /// colon.
        ///
        /// This is the hot path for object keys: the separator, quotes,
        /// escaped bytes, and colon are written with one capacity check.
        @inlinable
        func writeKey(_ value: String, initial: Bool, prettyPrinted: Bool = false) {
            guard !prettyPrinted else {
                writeElementSeparator(initial: initial, prettyPrinted: true)
                writeString(value)
                writeColon(prettyPrinted: true)
                return
            }

            var string = value
            string.withUTF8 { utf8 in
                buffer.pointee.appendJSONKey(utf8, needsComma: !initial)
            }
        }
    }
#endif
