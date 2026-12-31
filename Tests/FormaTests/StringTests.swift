#if SupportJSON
    import Testing
    @testable import FormaCore
    @testable import FormaJSON

    private struct SnakeCaseConversionCase: Sendable, CustomTestStringConvertible {
        let input: String
        let expected: String

        var testDescription: String {
            "\(String(reflecting: input)) → \(String(reflecting: expected))"
        }
    }

    @Test(arguments: [
        SnakeCaseConversionCase(input: "", expected: ""),
        SnakeCaseConversionCase(input: "_", expected: "_"),
        SnakeCaseConversionCase(input: "___", expected: "___"),
        SnakeCaseConversionCase(input: "one", expected: "one"),
        SnakeCaseConversionCase(input: "oneTwo", expected: "oneTwo"),
        SnakeCaseConversionCase(input: "one_two", expected: "oneTwo"),
        SnakeCaseConversionCase(input: "one_two_three", expected: "oneTwoThree"),
        // Leading and trailing underscores are preserved.
        SnakeCaseConversionCase(input: "_one_two_", expected: "_oneTwo_"),
        SnakeCaseConversionCase(input: "__one__two__", expected: "__oneTwo__"),
        // Empty components between underscores are dropped.
        SnakeCaseConversionCase(input: "a__b", expected: "aB"),
        // The first component is copied verbatim; later ones are capitalized.
        SnakeCaseConversionCase(input: "ONE_two", expected: "ONETwo"),
        SnakeCaseConversionCase(input: "one_TWO", expected: "oneTwo"),
        // Capitalization follows word boundaries, like `String.capitalized`.
        SnakeCaseConversionCase(input: "one_2two", expected: "one2Two"),
        SnakeCaseConversionCase(input: "one_two2_three", expected: "oneTwo2Three"),
        SnakeCaseConversionCase(input: "a_b-c", expected: "aB-C"),
        // Non-ASCII input goes through the Unicode-aware path.
        SnakeCaseConversionCase(input: "one_ä", expected: "oneÄ"),
        SnakeCaseConversionCase(input: "ä_one", expected: "äOne"),
        SnakeCaseConversionCase(input: "one_あ", expected: "oneあ"),
    ])
    private func `lowerCamelCaseFromSnakeCase`(_ testCase: SnakeCaseConversionCase) {
        #expect(testCase.input.lowerCamelCaseFromSnakeCase() == testCase.expected)
    }
#endif
