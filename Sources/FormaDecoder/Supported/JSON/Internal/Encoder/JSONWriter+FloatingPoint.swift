#if SupportJSON
    extension JSONWriter {

        /// Writes `value` as a JSON number.
        ///
        /// Finite values are written in the shortest decimal form that parses
        /// back to the same value. Non-finite values are written as the JSON5
        /// literals `Infinity`, `-Infinity`, and `NaN`, which ``JSONReader``
        /// accepts.
        @inlinable
        mutating func writeFloatingPoint<T: BinaryFloatingPoint>(_ value: T) {
            var string: String
            if value.isNaN {
                string = "NaN"
            } else if value.isInfinite {
                string = value.sign == .minus ? "-Infinity" : "Infinity"
            } else {
                string = String(describing: value)
            }

            append(bytes: string.utf8.span.bytes)
        }
    }
#endif
