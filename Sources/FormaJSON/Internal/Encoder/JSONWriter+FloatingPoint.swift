#if SupportJSON
    import FormaCore

    extension JSONWriter {

        /// Writes `value` as a JSON number.
        ///
        /// Finite values are written in the shortest decimal form that parses
        /// back to the same value. Non-finite values are written as the JSON5
        /// literals `Infinity`, `-Infinity`, and `NaN`, which ``JSONReader``
        /// accepts.
        @inlinable
        func writeFloatingPoint<T: BinaryFloatingPoint>(_ value: T) {
            if value.isNaN {
                let string: StaticString = "NaN"
                writeLiteral(string)
            } else if value.isInfinite {
                let string: StaticString = value.sign == .minus ? "-Infinity" : "Infinity"
                writeLiteral(string)
            } else {
                let string = String(describing: value)
                append(bytes: string.utf8.span.bytes)
            }
        }
    }
#endif
