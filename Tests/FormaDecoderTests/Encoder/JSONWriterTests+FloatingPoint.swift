#if SupportJSON
    import Foundation
    import Testing
    @testable import FormaDecoder

    private enum FloatingPointKind: Sendable, Hashable, CaseIterable, CustomStringConvertible {
        case float16
        case float
        case double
        case cgFloat

        var description: String {
            switch self {
            case .float16: return "Float16"
            case .float: return "Float"
            case .double: return "Double"
            case .cgFloat: return "CGFloat"
            }
        }

        func verify(_ input: String, expected: String, sourceLocation: SourceLocation) throws {
            switch self {
            case .float16:
                try verify(input, expected: expected, as: Float16.self, sourceLocation: sourceLocation)
            case .float:
                try verify(input, expected: expected, as: Float.self, sourceLocation: sourceLocation)
            case .double:
                try verify(input, expected: expected, as: Double.self, sourceLocation: sourceLocation)
            case .cgFloat:
                try verify(input, expected: expected, as: CGFloat.self, sourceLocation: sourceLocation)
            }
        }

        private func verify<T: BinaryFloatingPoint>(
            _ input: String,
            expected: String,
            as type: T.Type,
            sourceLocation: SourceLocation,
        ) throws {
            // Parse through `Double` so every kind interprets `input` the same way.
            guard let value = Double(input).map({ T($0) }) else {
                Issue.record(
                    "\(T.self) cannot represent \(String(reflecting: input))",
                    sourceLocation: sourceLocation,
                )
                return
            }

            var writer = JSONWriter()
            writer.writeFloatingPoint(value)
            let json = writer.string
            #expect(
                json == expected,
                "\(T.self) wrote \(String(reflecting: json)) instead of \(String(reflecting: expected))",
                sourceLocation: sourceLocation,
            )

            // Whatever the writer produced must parse back as the same value.
            var reader = JSONReader(json)
            let result = try reader.parseFloatingPoint(as: T.self)
            let isEOF = reader.source.isEOF(reader.cursor)
            #expect(
                isEOF,
                "\(T.self) did not reach EOF after \(String(reflecting: json))",
                sourceLocation: sourceLocation,
            )

            switch result {
            case .value(let parsed):
                if value.isNaN {
                    #expect(
                        parsed.isNaN,
                        "\(T.self) failed to parse back \(String(reflecting: json)) as NaN",
                        sourceLocation: sourceLocation,
                    )
                } else {
                    #expect(
                        parsed == value,
                        "\(T.self) failed to parse back \(String(reflecting: json))",
                        sourceLocation: sourceLocation,
                    )
                    #expect(
                        parsed.sign == value.sign,
                        "\(T.self) lost the sign of \(String(reflecting: json))",
                        sourceLocation: sourceLocation,
                    )
                }
            case .outOfRange(let received):
                Issue.record(
                    "\(T.self) reported \(String(reflecting: received)) as out of range",
                    sourceLocation: sourceLocation,
                )
            }
        }
    }

    private struct FloatingPointTestArgument: Sendable, CustomTestStringConvertible {
        let kind: FloatingPointKind
        let input: String
        let expected: String
        let sourceLocation: SourceLocation

        var testDescription: String {
            "kind: \(kind), input: \(String(reflecting: input)), expected: \(String(reflecting: expected))"
        }

        func verify() throws {
            try kind.verify(input, expected: expected, sourceLocation: sourceLocation)
        }
    }

    private enum FloatingPointTestCase: Sendable {
        /// Writes `input` with each kind in `kinds` and expects `expected`.
        case value(
            input: String,
            expected: String,
            kinds: [FloatingPointKind],
            sourceLocation: SourceLocation,
        )

        static func value(
            _ input: String,
            _ expected: String,
            kinds: [FloatingPointKind] = FloatingPointKind.allCases,
            sourceLocation: SourceLocation = #_sourceLocation,
        ) -> Self {
            .value(input: input, expected: expected, kinds: kinds, sourceLocation: sourceLocation)
        }

        var arguments: [FloatingPointTestArgument] {
            switch self {
            case .value(let input, let expected, let kinds, let sourceLocation):
                return kinds.map {
                    FloatingPointTestArgument(
                        kind: $0,
                        input: input,
                        expected: expected,
                        sourceLocation: sourceLocation,
                    )
                }
            }
        }
    }

    // `input` is the decimal text of the value and `expected` is the canonical
    // output the writer must produce. Each case runs for the listed kinds, and
    // the output is parsed back too.
    private let floatingPointTestCases: [FloatingPointTestCase] = [
        // Canonical decimal
        .value("0", "0.0"),
        .value("-0", "-0.0"),
        .value("1", "1.0"),
        .value("-1", "-1.0"),
        .value("12", "12.0"),
        .value("0.5", "0.5"),
        .value("-0.5", "-0.5"),
        .value("0.1", "0.1"),
        .value("0.25", "0.25"),
        .value("1.2", "1.2"),
        .value("1.5", "1.5"),
        .value("100", "100.0"),
        .value("65504", "65504.0"),

        // Exponent notation
        .value("1e-5", "1e-05"),
        .value("1e-4", "0.0001"),
        .value("1e3", "1000.0"),
        .value("1e15", "Infinity", kinds: [.float16]),
        .value("1e15", "1e+15", kinds: [.float]),
        .value("1e15", "1000000000000000.0", kinds: [.double, .cgFloat]),
        .value("1e16", "Infinity", kinds: [.float16]),
        .value("1e16", "1e+16", kinds: [.float, .double, .cgFloat]),
        .value("1e20", "Infinity", kinds: [.float16]),
        .value("1e20", "1e+20", kinds: [.float, .double, .cgFloat]),

        // Range limits
        .value("1e40", "Infinity", kinds: [.float16, .float]),
        .value("1e40", "1e+40", kinds: [.double, .cgFloat]),
        .value("1e-40", "0.0", kinds: [.float16]),
        .value("1e-40", "1e-40", kinds: [.float, .double, .cgFloat]),
        .value("-1e-40", "-0.0", kinds: [.float16]),
        .value("-1e-40", "-1e-40", kinds: [.float, .double, .cgFloat]),
        .value("1e-45", "0.0", kinds: [.float16]),
        .value("1e-45", "1e-45", kinds: [.float, .double, .cgFloat]),
        .value("5e-324", "0.0", kinds: [.float16, .float]),
        .value("5e-324", "5e-324", kinds: [.double, .cgFloat]),
        .value("-5e-324", "-0.0", kinds: [.float16, .float]),
        .value("-5e-324", "-5e-324", kinds: [.double, .cgFloat]),
        .value("6e-08", "6e-08"),

        // Precision limits
        .value("16777217", "Infinity", kinds: [.float16]),
        .value("16777217", "16777216.0", kinds: [.float]),
        .value("16777217", "16777217.0", kinds: [.double, .cgFloat]),
        .value("123456789.123456789", "Infinity", kinds: [.float16]),
        .value("123456789.123456789", "1.2345679e+08", kinds: [.float]),
        .value("123456789.123456789", "123456789.12345679", kinds: [.double, .cgFloat]),

        // Greatest finite values
        .value("3.4028235e+38", "Infinity", kinds: [.float16]),
        .value("3.4028235e+38", "3.4028235e+38", kinds: [.float, .double, .cgFloat]),
        .value("1.7976931348623157e+308", "Infinity", kinds: [.float16, .float]),
        .value("1.7976931348623157e+308", "1.7976931348623157e+308", kinds: [.double, .cgFloat]),

        // Non-finite values use the JSON5 literals
        .value("Infinity", "Infinity"),
        .value("-Infinity", "-Infinity"),
        .value("NaN", "NaN"),
    ]

    @Test(arguments: floatingPointTestCases.flatMap(\.arguments))
    private func `test writeFloatingPoint, writes the shortest round-tripping decimal`(
        _ testCase: FloatingPointTestArgument
    ) async throws {
        try testCase.verify()
    }

    @Test
    func `test writeFloatingPoint, appends to the existing output`() {
        var writer = JSONWriter()
        writer.writeFloatingPoint(1.5 as Double)
        writer.writeFloatingPoint(-0.25 as Float)
        writer.writeFloatingPoint(0.0 as Float16)
        #expect(writer.string == "1.5-0.250.0")
    }

    @Test(arguments: [1, 2, 3, 7, 63, 64, 65])
    private func `test writeFloatingPoint, grows the buffer`(capacity: Int) {
        var writer = JSONWriter(capacity: capacity)
        writer.writeFloatingPoint(Double.greatestFiniteMagnitude)
        #expect(writer.string == "1.7976931348623157e+308")
    }

    @Test
    func `test finish, hands the written floating-point bytes to Data`() {
        var writer = JSONWriter()
        writer.writeFloatingPoint(1.5 as Double)
        let data = writer.finish()
        #expect(data == Data("1.5".utf8))
    }
#endif
