#if SupportJSON
    public import struct Foundation::Date
    public import FormaCore

    package extension JSONParser {
        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode(_: Date.Type) throws(DecodingError) -> Date {
            switch session.options.pointee.dateDecodingStrategy {
            case .deferredToDate:
                return Date(timeIntervalSinceReferenceDate: try decode(Double.self))

            case .secondsSince1970:
                return Date(timeIntervalSince1970: try decode(Double.self))

            case .millisecondsSince1970:
                return Date(timeIntervalSince1970: try decode(Double.self) / 1000)

            case .iso8601:
                if let date = reader.parseISO8601DateFast() {
                    return date
                }
                let string = try decode(String.self)
                guard let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string) else {
                    throw .dataCorrupted(
                        .init(
                            codingPath: session.codingPath,
                            debugDescription: "Expected date string to be ISO8601-formatted.",
                            location: reader.location(),
                        )
                    )
                }
                return date

            case .formatted(let formatter):
                let string = try decode(String.self)
                guard let date = formatter.date(from: string) else {
                    let format = formatter.dateFormat ?? "custom"
                    throw .dataCorrupted(
                        .init(
                            codingPath: session.codingPath,
                            debugDescription: "Expected date string to be \(format)-formatted.",
                            location: reader.location(),
                        )
                    )
                }
                return date

            case .custom(let custom):
                return try withAnyDecoder { decoder throws(DecodingError) in
                    try custom(&decoder)
                }
            }
        }
    }
    extension JSONReader {
        /// Parses the common RFC 3339 / ISO 8601 form directly from the UTF-8
        /// source, without materializing a `String` or invoking `ISO8601FormatStyle`.
        ///
        /// Returns `nil` with the cursor unchanged for any other form so the
        /// general ISO8601 parser can handle it.
        @inline(always)
        mutating func parseISO8601DateFast() -> Date? {
            let bytes = source.bytes
            let start = cursor.value
            guard start + 21 <= bytes.count else { return nil }
            let quote = bytes[start]
            guard quote == ._doubleQuote || quote == ._singleQuote else { return nil }
            let base = start + 1
            guard base + 19 < bytes.count else { return nil }

            @inline(always)
            func digit(_ offset: Int) -> UInt8? {
                let byte = bytes[base + offset]
                guard ._0 <= byte && byte <= ._9 else { return nil }
                return byte - ._0
            }

            guard
                let y0 = digit(0), let y1 = digit(1), let y2 = digit(2), let y3 = digit(3),
                bytes[base + 4] == ._minus,
                let m0 = digit(5), let m1 = digit(6),
                bytes[base + 7] == ._minus,
                let d0 = digit(8), let d1 = digit(9),
                bytes[base + 10] == ._uppercaseT || bytes[base + 10] == ._lowercaseT,
                let h0 = digit(11), let h1 = digit(12),
                bytes[base + 13] == ._colon,
                let min0 = digit(14), let min1 = digit(15),
                bytes[base + 16] == ._colon,
                let s0 = digit(17), let s1 = digit(18)
            else { return nil }

            let year = Int(y0) * 1000 + Int(y1) * 100 + Int(y2) * 10 + Int(y3)
            let month = Int(m0) * 10 + Int(m1)
            let day = Int(d0) * 10 + Int(d1)
            let hour = Int(h0) * 10 + Int(h1)
            let minute = Int(min0) * 10 + Int(min1)
            let second = Int(s0) * 10 + Int(s1)

            guard
                year >= 1,
                1...12 ~= month,
                1...31 ~= day,
                hour <= 23,
                minute <= 59,
                second <= 59
            else { return nil }

            let isLeap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
            let daysInMonth: Int
            switch month {
            case 2: daysInMonth = isLeap ? 29 : 28
            case 4, 6, 9, 11: daysInMonth = 30
            default: daysInMonth = 31
            }
            guard day <= daysInMonth else { return nil }

            var index = base + 19
            var fraction = 0.0
            if index < bytes.count, bytes[index] == ._dot {
                index += 1
                var mantissa: UInt64 = 0
                var fractionDigits = 0
                while index < bytes.count {
                    let byte = bytes[index]
                    guard ._0 <= byte && byte <= ._9 else { break }
                    guard fractionDigits < 18 else { return nil }
                    mantissa = mantissa * 10 + UInt64(byte - ._0)
                    fractionDigits += 1
                    index += 1
                }
                guard fractionDigits > 0 else { return nil }
                fraction = Double(mantissa)
                for _ in 0..<fractionDigits {
                    fraction /= 10
                }
            }

            var offsetSeconds = 0
            guard index < bytes.count else { return nil }
            if bytes[index] == UInt8(ascii: "Z") || bytes[index] == UInt8(ascii: "z") {
                index += 1
            } else if bytes[index] == ._plus || bytes[index] == ._minus {
                let negative = bytes[index] == ._minus
                guard index + 6 <= bytes.count,
                    ._0 <= bytes[index + 1], bytes[index + 1] <= ._9,
                    ._0 <= bytes[index + 2], bytes[index + 2] <= ._9,
                    bytes[index + 3] == ._colon,
                    ._0 <= bytes[index + 4], bytes[index + 4] <= ._9,
                    ._0 <= bytes[index + 5], bytes[index + 5] <= ._9
                else { return nil }
                let offsetHour = Int(bytes[index + 1] - ._0) * 10 + Int(bytes[index + 2] - ._0)
                let offsetMinute = Int(bytes[index + 4] - ._0) * 10 + Int(bytes[index + 5] - ._0)
                guard offsetHour <= 23, offsetMinute <= 59 else { return nil }
                offsetSeconds = (offsetHour * 3600 + offsetMinute * 60) * (negative ? -1 : 1)
                index += 6
            } else {
                return nil
            }

            guard index < bytes.count, bytes[index] == quote,
                source.isTokenBoundary(at: Cursor(value: index + 1))
            else { return nil }

            // Howard Hinnant's civil-to-days algorithm.
            let adjustedYear = year - (month <= 2 ? 1 : 0)
            let era = (adjustedYear >= 0 ? adjustedYear : adjustedYear - 399) / 400
            let yearOfEra = adjustedYear - era * 400
            let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
            let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
            let daysSince1970 = era * 146_097 + dayOfEra - 719_468

            let epochSeconds =
                daysSince1970 * 86_400
                + hour * 3600
                + minute * 60
                + second
                - offsetSeconds

            cursor = Cursor(value: index + 1)
            return Date(timeIntervalSince1970: Double(epochSeconds) + fraction)
        }
    }
#endif
