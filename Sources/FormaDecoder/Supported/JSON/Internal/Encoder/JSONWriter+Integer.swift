#if SupportJSON
    extension JSONWriter {

        /// Writes `value` as a decimal JSON number.
        ///
        /// Digits are generated from the magnitude into a temporary buffer, so
        /// the most negative value of each type (e.g. `Int8.min`) is written
        /// correctly too, and the result is appended with a single copy.
        @inlinable
        mutating func writeInteger<T: FixedWidthInteger>(_ value: T) {
            // Enough for a sign and every decimal digit of `T`.
            withUnsafeTemporaryAllocation(of: UInt8.self, capacity: T.bitWidth / 3 + 3) { digits in
                var start = digits.count

                var magnitude = value.magnitude
                repeat {
                    start -= 1
                    digits[start] = ._0 + UInt8(truncatingIfNeeded: magnitude % 10)
                    magnitude /= 10
                } while magnitude != 0

                if value < 0 {
                    start -= 1
                    digits[start] = ._minus
                }

                let bytes = UnsafeRawBufferPointer(
                    start: digits.baseAddress! + start,
                    count: digits.count - start,
                )
                buffer.append(bytes: RawSpan(_unsafeBytes: bytes))
            }
        }
    }
#endif
