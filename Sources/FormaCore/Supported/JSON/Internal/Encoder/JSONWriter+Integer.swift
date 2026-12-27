#if SupportJSON
    extension JSONWriter {

        /// Fast path: digit generation using repeated division by 10.
        /// This is the standard approach but with the temporary buffer
        /// pre-sized for the specific integer type.
        @inlinable
        func writeInteger<T: FixedWidthInteger>(_ value: T) {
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

                appendBytes(digits.baseAddress! + start, byteCount: digits.count - start)
            }
        }
    }
#endif
