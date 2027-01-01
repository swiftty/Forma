import Foundation
import FormaCore

private extension String {
    var isExplicitInfinityLiteral: Bool {
        switch self {
        case "Infinity", "+Infinity", "-Infinity":
            return true
        default:
            return false
        }
    }
}

private extension BinaryFloatingPoint {
    @specialized(where Self == Float)
    @specialized(where Self == Double)
    @specialized(where Self == CGFloat)
    static func from(_ string: String) -> Self? {
        let string =
            string.hasPrefix("0X") || string.dropFirst().hasPrefix("0X")  // -0X..., +0X...
            ? string.replacingOccurrences(of: "0X", with: "0x")
            : string

        switch self {
        case let type as Float.Type:
            guard let raw = type.init(string) else {
                return nil
            }
            return self.init(raw)

        case let type as Double.Type:
            guard let raw = type.init(string) else {
                return nil
            }
            return self.init(raw)

        case is CGFloat.Type:
            guard let raw = CGFloat.NativeType(string) else {
                return nil
            }
            return self.init(raw)

        default:
            guard let raw = Double(string) else {
                return nil
            }
            return self.init(raw)
        }
    }
}

/// Exactly representable powers of ten, used by the decimal fast path.
private let jsonDecimalPowersOfTen: [Double] = {
    var result: [Double] = [1]
    for _ in 1...22 {
        result.append(result[result.count - 1] * 10)
    }
    return result
}()

extension JSONReader {

    enum FloatingPointResult<T: BinaryFloatingPoint>: Equatable {
        case value(T)
        /// The finite literal did not fit in `T`.
        ///
        /// `received` contains the whole numeric token, from its first
        /// character up to EOF or the next JSON delimiter.
        case outOfRange(received: String)

        var parseSucceeded: Bool {
            if case .value = self {
                return true
            }
            return false
        }
    }

    mutating func parseFloatingPoint<T: BinaryFloatingPoint>(as type: T.Type) throws(JSONError)
        -> FloatingPointResult<
            T
        >
    {
        if let value = parseFastDecimal(as: type) {
            return .value(value)
        }

        let start = cursor
        var scan = cursor

        // An optional leading sign applies to every JSON5 numeric form.
        if let byte = source[scan], byte == ._plus || byte == ._minus {
            scan.increment()
        }

        if matchesASCII("Infinity", at: scan) {
            scan.increment(by: 8)
            try requireTokenBoundary(at: scan)
            return try finish(type, from: start, to: scan)
        }

        if matchesASCII("NaN", at: scan) {
            scan.increment(by: 3)
            try requireTokenBoundary(at: scan)
            return try finish(type, from: start, to: scan)
        }

        // Hexadecimal integer literal.
        if source[scan] == ._0,
            let marker = source[scan, offset: 1],
            marker == ._x || marker == ._X
        {
            scan.increment(by: 2)
            guard source[scan]?._hexDigitValue != nil else {
                throw .invalidType(at: source.location(at: scan))
            }
            while source[scan]?._hexDigitValue != nil {
                scan.increment()
            }
            try requireTokenBoundary(at: scan)
            return try finish(type, from: start, to: scan)
        }

        // Decimal literal.
        if source[scan] == ._dot {
            // `.5` has no integer part, but requires at least one fraction digit.
            scan.increment()
            guard isDecimalDigit(source[scan]) else {
                throw .invalidType(at: source.location(at: scan))
            }
            repeat { scan.increment() } while isDecimalDigit(source[scan])
        } else {
            if source[scan] == ._0 {
                // A leading zero cannot be followed by more integer digits.
                scan.increment()
            } else if let byte = source[scan], ._1 <= byte, byte <= ._9 {
                scan.increment()
                while let byte = source[scan], ._0 <= byte, byte <= ._9 {
                    scan.increment()
                }
            } else {
                throw .invalidType(at: source.location(at: scan))
            }

            if source[scan] == ._dot {
                scan.increment()
                while isDecimalDigit(source[scan]) {
                    scan.increment()
                }
            }
        }

        // An exponent is only consumed when it is complete, so an incomplete
        // exponent leaves the failure at the end of the mantissa.
        if source[scan] == ._e || source[scan] == ._E {
            var probe = scan.incremented()
            if let byte = source[probe], byte == ._plus || byte == ._minus {
                probe.increment()
            }
            if isDecimalDigit(source[probe]) {
                probe.increment()
                while isDecimalDigit(source[probe]) {
                    probe.increment()
                }
                scan = probe
            }
        }

        try requireTokenBoundary(at: scan)
        return try finish(type, from: start, to: scan)
    }

    /// Fast path for plain decimal numbers (`-12.5`, `0`, `.5`), converting
    /// directly from the source bytes in a single pass.
    ///
    /// Returns `nil` without moving the cursor for exponents, hexadecimal,
    /// `Infinity`/`NaN`, malformed input and values the exact path cannot
    /// represent; the general parser handles those and reports errors.
    @specialized(where T == Float)
    @specialized(where T == Double)
    @specialized(where T == CGFloat)
    private mutating func parseFastDecimal<T: BinaryFloatingPoint>(
        as type: T.Type
    ) -> T? {
        let bytes = source.bytes
        let limit = bytes.count
        var index = cursor.value
        guard index < limit else { return nil }

        var negative = false
        switch bytes[index] {
        case ._minus:
            negative = true
            index += 1
        case ._plus:
            index += 1
        default:
            break
        }
        guard index < limit else { return nil }

        var mantissa: UInt64 = 0
        var exponent = 0
        var sawDigit = false

        if bytes[index] == ._0 {
            sawDigit = true
            index += 1
            if index < limit, bytes[index] >= ._0, bytes[index] <= ._9 {
                return nil
            }
        } else if bytes[index] >= ._1, bytes[index] <= ._9 {
            while index < limit, bytes[index] >= ._0, bytes[index] <= ._9 {
                let digit = UInt64(bytes[index] - ._0)
                let (shifted, overflow) = mantissa.multipliedReportingOverflow(by: 10)
                guard !overflow, shifted <= UInt64.max - digit else { return nil }
                mantissa = shifted + digit
                sawDigit = true
                index += 1
            }
        }

        if index < limit, bytes[index] == ._dot {
            index += 1
            while index < limit, bytes[index] >= ._0, bytes[index] <= ._9 {
                let digit = UInt64(bytes[index] - ._0)
                let (shifted, overflow) = mantissa.multipliedReportingOverflow(by: 10)
                guard !overflow, shifted <= UInt64.max - digit else { return nil }
                mantissa = shifted + digit
                exponent -= 1
                sawDigit = true
                index += 1
            }
        }

        guard sawDigit else { return nil }
        guard source.isTokenBoundary(at: Cursor(value: index)) else { return nil }

        let (precisionLimit, maxExactPower) = fastDecimalLimits(for: T.self)
        guard
            mantissa <= precisionLimit,
            exponent >= -maxExactPower,
            exponent <= maxExactPower
        else {
            return nil
        }

        let magnitude = T(mantissa)
        let scale = T(jsonDecimalPowersOfTen[exponent >= 0 ? exponent : -exponent])
        let value = exponent >= 0 ? magnitude * scale : magnitude / scale
        guard value.isFinite else { return nil }
        cursor = Cursor(value: index)
        return negative ? -value : value
    }

    @inline(__always)
    private func fastDecimalLimits<T: BinaryFloatingPoint>(for type: T.Type) -> (UInt64, Int) {
        switch T.significandBitCount {
        case 52:
            return (UInt64(1) << 53, 22)
        case 23:
            return (UInt64(1) << 24, 10)
        case 10:
            return (UInt64(1) << 11, 4)
        default:
            let precisionLimit = UInt64(1) << UInt64(T.significandBitCount + 1)
            var maxExactPower = 0
            var fivePower: UInt64 = 1
            while fivePower <= precisionLimit / 5 {
                fivePower *= 5
                maxExactPower += 1
            }
            return (precisionLimit, maxExactPower)
        }
    }

    /// Parses the numeric token in `start..<end` and advances the cursor on success.
    ///
    /// On `.outOfRange` the cursor is left at `start`, matching the other
    /// numeric parsers.
    private mutating func finish<T: BinaryFloatingPoint>(
        _ type: T.Type,
        from start: Cursor,
        to end: Cursor,
    ) throws(JSONError) -> FloatingPointResult<T> {
        let parsed = try result(for: type, from: start, to: end)
        if parsed.parseSucceeded {
            cursor = end
        }
        return parsed
    }

    private func result<T: BinaryFloatingPoint>(
        for _: T.Type,
        from start: Cursor,
        to end: Cursor,
    ) throws(JSONError) -> FloatingPointResult<T> {
        // Parsing through `String` and `T.init(_:)` copies the token and
        // runs the full generic grammar. A plain decimal with a small
        // mantissa and exponent converts exactly with one arithmetic
        // operation, so handle it straight from the bytes.
        if let value = fastNumber(as: T.self, from: start, to: end) {
            return .value(value)
        }

        return try source.extracting(unchecked: start..<end).withTemporaryString {
            str throws(JSONError) -> FloatingPointResult<T> in
            guard let number = T.from(str) else {
                // Invalid numeric strings tend to have the problem toward the
                // rear of the consumed text, so report the last consumed
                // character rather than the start of the literal.
                throw .brokenJSON(at: source.location(at: end.incremented(by: -1)))
            }
            if number.isInfinite, !str.isExplicitInfinityLiteral {
                // A finite literal that does not fit in `T` is out of range.
                // Explicit "Infinity" literals are valid and must not be rejected.
                return .outOfRange(received: str)
            }
            return .value(number)
        }
    }

    /// Converts a plain decimal token exactly for any binary floating point type.
    ///
    /// The token is read as `mantissa * 10^exponent`. When the mantissa and
    /// the power of ten are exactly representable in `T`, the final
    /// multiplication or division rounds exactly once and yields the
    /// correctly rounded result.
    @specialized(where T == Float)
    @specialized(where T == Double)
    @specialized(where T == CGFloat)
    private func fastNumber<T: BinaryFloatingPoint>(
        as type: T.Type,
        from start: Cursor,
        to end: Cursor,
    ) -> T? {
        let bytes = source.bytes
        var index = start.value
        let limit = end.value
        guard index < limit else { return nil }

        var negative = false
        switch bytes[index] {
        case ._minus:
            negative = true
            index += 1
        case ._plus:
            index += 1
        default:
            break
        }

        var mantissa: UInt64 = 0
        var exponent = 0
        var sawDigit = false

        while index < limit, bytes[index] >= ._0, bytes[index] <= ._9 {
            let digit = UInt64(bytes[index] - ._0)
            let (shifted, overflow) = mantissa.multipliedReportingOverflow(by: 10)
            guard !overflow, shifted <= UInt64.max - digit else { return nil }
            mantissa = shifted + digit
            sawDigit = true
            index += 1
        }

        if index < limit, bytes[index] == ._dot {
            index += 1
            while index < limit, bytes[index] >= ._0, bytes[index] <= ._9 {
                let digit = UInt64(bytes[index] - ._0)
                let (shifted, overflow) = mantissa.multipliedReportingOverflow(by: 10)
                guard !overflow, shifted <= UInt64.max - digit else { return nil }
                mantissa = shifted + digit
                exponent -= 1
                sawDigit = true
                index += 1
            }
        }

        if index < limit, bytes[index] == ._e || bytes[index] == ._E {
            index += 1
            var exponentNegative = false
            if index < limit, bytes[index] == ._minus {
                exponentNegative = true
                index += 1
            } else if index < limit, bytes[index] == ._plus {
                index += 1
            }
            var parsedExponent = 0
            var sawExponentDigit = false
            while index < limit, bytes[index] >= ._0, bytes[index] <= ._9 {
                parsedExponent = parsedExponent * 10 + Int(bytes[index] - ._0)
                guard parsedExponent <= 1_000 else { return nil }
                sawExponentDigit = true
                index += 1
            }
            guard sawExponentDigit else { return nil }
            exponent += exponentNegative ? -parsedExponent : parsedExponent
        }

        // Largest k for which 10^k is exactly representable in `T`.
        let precisionLimit = UInt64(1) << UInt64(T.significandBitCount + 1)
        var maxExactPower = 0
        var fivePower: UInt64 = 1
        while fivePower <= precisionLimit / 5 {
            fivePower *= 5
            maxExactPower += 1
        }

        guard
            index == limit,
            sawDigit,
            mantissa <= precisionLimit,
            exponent >= -maxExactPower,
            exponent <= maxExactPower
        else {
            return nil
        }

        let magnitude = T(mantissa)
        let scale = T(jsonDecimalPowersOfTen[exponent >= 0 ? exponent : -exponent])
        let value = exponent >= 0 ? magnitude * scale : magnitude / scale
        // Overflow is reported as out-of-range by the string path, so let
        // it decide instead of returning an infinity here.
        guard value.isFinite else { return nil }
        return negative ? -value : value
    }

    private func requireTokenBoundary(at cursor: Cursor) throws(JSONError) {
        guard source.isTokenBoundary(at: cursor) else {
            throw .invalidType(at: source.location(at: cursor))
        }
    }

    private func matchesASCII(_ literal: StaticString, at cursor: Cursor) -> Bool {
        var position = cursor
        var matches = true
        literal.withUTF8Buffer { buffer in
            for byte in buffer {
                guard let actual = source[position], actual == byte else {
                    matches = false
                    return
                }
                position.increment()
            }
        }
        return matches
    }

    @inline(__always)
    private func isDecimalDigit(_ byte: UInt8?) -> Bool {
        guard let byte else { return false }
        return UInt8._0 <= byte && byte <= UInt8._9
    }
}
