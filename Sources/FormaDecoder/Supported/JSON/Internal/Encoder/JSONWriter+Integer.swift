#if SupportJSON
    extension JSONWriter {

        /// Writes `value` as a decimal JSON number.
        ///
        /// Digits are generated from the magnitude, so the most negative value
        /// of each type (e.g. `Int8.min`) is written correctly too.
        @inlinable
        mutating func writeInteger<T: FixedWidthInteger>(_ value: T) {
            if value < 0 {
                append(._minus)
            }

            var magnitude = value.magnitude
            let start = count
            repeat {
                append(._0 + UInt8(truncatingIfNeeded: magnitude % 10))
                magnitude /= 10
            } while magnitude != 0

            // Digits were produced least-significant first.
            var low = start
            var high = count - 1
            while low < high {
                let byte = self[low]
                self[low] = self[high]
                self[high] = byte
                low += 1
                high -= 1
            }
        }
    }
#endif
