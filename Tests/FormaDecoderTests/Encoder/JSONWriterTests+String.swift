#if SupportJSON
    import Testing
    @testable import FormaDecoder
    import Foundation

    private struct StringTestArgument: Sendable, CustomTestStringConvertible {
        let input: String
        let expected: String
        let sourceLocation: SourceLocation

        var testDescription: String {
            "input: \(String(reflecting: input)), expected: \(String(reflecting: expected))"
        }

        func verify() throws {
            var writer = JSONWriter()
            writer.writeString(input)
            let json = writer.string
            #expect(
                json == expected,
                "wrote \(String(reflecting: json)) instead of \(String(reflecting: expected))",
                sourceLocation: sourceLocation,
            )

            // Whatever the writer produced must parse back as the same string.
            var reader = JSONReader(json)
            let parsed = try reader.parseStringValue()
            let isEOF = reader.source.isEOF(reader.cursor)
            #expect(
                parsed == input,
                "failed to parse back \(String(reflecting: json))",
                sourceLocation: sourceLocation,
            )
            #expect(
                isEOF,
                "did not reach EOF after \(String(reflecting: json))",
                sourceLocation: sourceLocation,
            )
        }
    }

    private func stringCase(
        _ input: String,
        _ expected: String,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) -> StringTestArgument {
        StringTestArgument(input: input, expected: expected, sourceLocation: sourceLocation)
    }

    // `input` is the string to write and `expected` is the canonical JSON the
    // writer must produce. The output is parsed back too.
    private let stringTestCases: [StringTestArgument] = [
        // Plain text
        stringCase("", "\"\""),
        stringCase("abc", "\"abc\""),
        stringCase("123", "\"123\""),

        // Escaped characters
        stringCase("\"", "\"\\\"\""),
        stringCase("\\", "\"\\\\\""),
        stringCase("a\"b", "\"a\\\"b\""),
        stringCase("a\\b", "\"a\\\\b\""),

        // Control characters with short escapes
        stringCase("\u{08}", "\"\\b\""),
        stringCase("\u{09}", "\"\\t\""),
        stringCase("\u{0A}", "\"\\n\""),
        stringCase("\u{0C}", "\"\\f\""),
        stringCase("\u{0D}", "\"\\r\""),

        // Other control characters use \u00XX
        stringCase("\u{00}", "\"\\u0000\""),
        stringCase("\u{01}", "\"\\u0001\""),
        stringCase("\u{0B}", "\"\\u000b\""),
        stringCase("\u{1F}", "\"\\u001f\""),

        // Non-ASCII characters are copied as UTF-8
        stringCase("日本語", "\"日本語\""),
        stringCase("é", "\"é\""),
        stringCase("😀", "\"😀\""),
        stringCase("👨‍👩‍👧‍👦", "\"👨‍👩‍👧‍👦\""),
        stringCase("\u{2028}", "\"\u{2028}\""),
        stringCase("\u{7F}", "\"\u{7F}\""),

        // Mixed content
        stringCase("a\nb\tc", "\"a\\nb\\tc\""),
        stringCase("{\"key\": \"value\"}", "\"{\\\"key\\\": \\\"value\\\"}\""),
    ]

    @Test(arguments: stringTestCases)
    private func `test writeString, writes the escaped string`(_ testCase: StringTestArgument) async throws {
        try testCase.verify()
    }

    @Test
    func `test writeString, escapes every control character`() throws {
        var input = ""
        for value in UInt8.min...0x1F {
            input.unicodeScalars.append(Unicode.Scalar(value))
        }

        var writer = JSONWriter()
        writer.writeString(input)
        let json = writer.string

        var reader = JSONReader(json)
        let parsed = try reader.parseStringValue()
        let isEOF = reader.source.isEOF(reader.cursor)
        #expect(parsed == input)
        #expect(isEOF)
    }

    @Test
    func `test writeString, appends to the existing output`() {
        var writer = JSONWriter()
        writer.writeInteger(1 as Int8)
        writer.writeString("a\nb")
        #expect(writer.string == "1\"a\\nb\"")
    }

    @Test(arguments: [1, 2, 3, 7, 63, 64, 65])
    private func `test writeString, grows the buffer`(capacity: Int) {
        var writer = JSONWriter(capacity: capacity)
        writer.writeString("a\nbcdefghij")
        #expect(writer.string == "\"a\\nbcdefghij\"")
    }

    @Test
    func `test finish, hands the written string bytes to Data`() {
        var writer = JSONWriter()
        writer.writeString("a\n")
        let data = writer.finish()
        #expect(data == Data("\"a\\n\"".utf8))
    }
#endif
