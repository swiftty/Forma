#if SupportJSON
    import Foundation
    import Testing
    @testable import FormaDecoder

    private enum IntegerKind: Sendable, Hashable, CaseIterable, CustomStringConvertible {
        case int8
        case uint8
        case int128
        case uint128

        var description: String {
            switch self {
            case .int8: return "Int8"
            case .uint8: return "UInt8"
            case .int128: return "Int128"
            case .uint128: return "UInt128"
            }
        }

        /// Whether the kind's integer type can represent `input`.
        func canRepresent(_ input: String) -> Bool {
            switch self {
            case .int8: return Int8(input) != nil
            case .uint8: return UInt8(input) != nil
            case .int128: return Int128(input) != nil
            case .uint128: return UInt128(input) != nil
            }
        }

        func verify(_ input: String, expected: String, sourceLocation: SourceLocation) throws {
            switch self {
            case .int8: try verify(input, expected: expected, as: Int8.self, sourceLocation: sourceLocation)
            case .uint8: try verify(input, expected: expected, as: UInt8.self, sourceLocation: sourceLocation)
            case .int128: try verify(input, expected: expected, as: Int128.self, sourceLocation: sourceLocation)
            case .uint128: try verify(input, expected: expected, as: UInt128.self, sourceLocation: sourceLocation)
            }
        }

        private func verify<T: FixedWidthInteger>(
            _ input: String,
            expected: String,
            as type: T.Type,
            sourceLocation: SourceLocation,
        ) throws {
            guard let value = T(input) else {
                Issue.record(
                    "\(T.self) cannot represent \(String(reflecting: input))",
                    sourceLocation: sourceLocation,
                )
                return
            }

            var writer = JSONWriter()
            writer.writeInteger(value)
            let json = writer.string
            #expect(
                json == expected,
                "\(T.self) wrote \(String(reflecting: json)) instead of \(String(reflecting: expected))",
                sourceLocation: sourceLocation,
            )

            // Whatever the writer produced must parse back as the same value.
            var reader = JSONReader(json)
            let result = try reader.parseInteger(as: T.self)
            let isEOF = reader.source.isEOF(reader.cursor)
            #expect(
                result == .value(value),
                "\(T.self) failed to parse back \(String(reflecting: json))",
                sourceLocation: sourceLocation,
            )
            #expect(
                isEOF,
                "\(T.self) did not reach EOF after \(String(reflecting: json))",
                sourceLocation: sourceLocation,
            )
        }
    }

    private struct IntegerTestArgument: Sendable, CustomTestStringConvertible {
        let kind: IntegerKind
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

    private enum IntegerTestCase: Sendable {
        /// Writes `input` with every kind that can represent it and expects `expected`.
        case integer(input: String, expected: String, sourceLocation: SourceLocation)
        /// Writes every value of an 8-bit kind.
        case exhaustive(kind: IntegerKind, sourceLocation: SourceLocation)

        static func integer(
            _ input: String,
            _ expected: String,
            sourceLocation: SourceLocation = #_sourceLocation,
        ) -> Self {
            .integer(input: input, expected: expected, sourceLocation: sourceLocation)
        }

        static func exhaustive(
            _ kind: IntegerKind,
            sourceLocation: SourceLocation = #_sourceLocation,
        ) -> Self {
            .exhaustive(kind: kind, sourceLocation: sourceLocation)
        }

        var arguments: [IntegerTestArgument] {
            switch self {
            case .integer(let input, let expected, let sourceLocation):
                let kinds = IntegerKind.allCases.filter { $0.canRepresent(input) }
                if kinds.isEmpty {
                    Issue.record(
                        "no integer kind can represent \(String(reflecting: input))",
                        sourceLocation: sourceLocation,
                    )
                }
                return kinds.map {
                    IntegerTestArgument(kind: $0, input: input, expected: expected, sourceLocation: sourceLocation)
                }

            case .exhaustive(.int8, let sourceLocation):
                return (Int8.min...Int8.max).map {
                    IntegerTestArgument(
                        kind: .int8,
                        input: String($0),
                        expected: String($0),
                        sourceLocation: sourceLocation,
                    )
                }

            case .exhaustive(.uint8, let sourceLocation):
                return (UInt8.min...UInt8.max).map {
                    IntegerTestArgument(
                        kind: .uint8,
                        input: String($0),
                        expected: String($0),
                        sourceLocation: sourceLocation,
                    )
                }

            case .exhaustive(let kind, let sourceLocation):
                Issue.record(
                    "exhaustive testing is not supported for \(kind)",
                    sourceLocation: sourceLocation,
                )
                return []
            }
        }
    }

    // `input` is the decimal text of the value and `expected` is the canonical
    // output the writer must produce. Each case runs for every kind whose
    // integer type can represent `input`, and the output is parsed back too.
    private let integerTestCases: [IntegerTestCase] = [
        // Canonical decimal
        .integer("0", "0"),
        .integer("1", "1"),
        .integer("12", "12"),
        .integer("100", "100"),
        .integer("127", "127"),
        .integer("+0", "0"),
        .integer("+1", "1"),
        .integer("+127", "127"),
        .integer("-0", "0"),
        .integer("-1", "-1"),
        .integer("-20", "-20"),
        .integer("-128", "-128"),

        // Above the signed 8-bit range
        .integer("128", "128"),
        .integer("255", "255"),
        .integer("256", "256"),
        .integer("999999", "999999"),

        // Width limits
        .integer(
            "170141183460469231731687303715884105727",
            "170141183460469231731687303715884105727",
        ),
        .integer(
            "170141183460469231731687303715884105728",
            "170141183460469231731687303715884105728",
        ),
        .integer(
            "-170141183460469231731687303715884105728",
            "-170141183460469231731687303715884105728",
        ),
        .integer(
            "340282366920938463463374607431768211455",
            "340282366920938463463374607431768211455",
        ),

        // Every value of the 8-bit kinds
        .exhaustive(.int8),
        .exhaustive(.uint8),
    ]

    @Test(arguments: integerTestCases.flatMap(\.arguments))
    private func `test writeInteger, writes the canonical decimal`(_ testCase: IntegerTestArgument) async throws {
        try testCase.verify()
    }

    @Test
    func `test writeInteger, appends to the existing output`() {
        var writer = JSONWriter()
        writer.writeInteger(12 as Int8)
        writer.writeInteger(-3 as Int8)
        writer.writeInteger(0 as Int8)
        #expect(writer.string == "12-30")
    }

    @Test(arguments: [1, 2, 3, 7, 63, 64, 65])
    private func `test writeInteger, grows the buffer`(capacity: Int) {
        var writer = JSONWriter(capacity: capacity)
        writer.writeInteger(UInt128.max)
        #expect(writer.string == "340282366920938463463374607431768211455")
    }

    @Test
    func `test finish, hands the written bytes to Data`() {
        var writer = JSONWriter()
        writer.writeInteger(123 as Int8)
        let data = writer.finish()
        #expect(data == Data("123".utf8))
    }
#endif
