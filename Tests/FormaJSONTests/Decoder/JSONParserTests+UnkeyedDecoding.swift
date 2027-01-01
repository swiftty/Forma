import Testing
@testable import FormaCore
@testable import FormaJSON

private enum UnkeyedDecodingFailure: Sendable, CustomStringConvertible {
    case dataCorrupted
    case typeMismatch(expected: String)

    var description: String {
        switch self {
        case .dataCorrupted:
            "dataCorrupted"
        case .typeMismatch(let expected):
            "typeMismatch(expected: \(expected))"
        }
    }

    func matches(_ error: DecodingError) -> Bool {
        switch (self, error) {
        case (.dataCorrupted, .dataCorrupted):
            true
        case (.typeMismatch(let expected), .typeMismatch(let actual, _)):
            expected == "\(actual)"
        default:
            false
        }
    }
}

private struct UnkeyedDecodingCase: Sendable, CustomTestStringConvertible {
    let name: String
    let verify: @Sendable () -> Void

    var testDescription: String { name }

    init(
        _ name: String,
        sourceLocation: SourceLocation = #_sourceLocation,
        verify: @escaping @Sendable () throws -> Void,
    ) {
        self.name = name
        self.verify = {
            do {
                try verify()
            } catch {
                Issue.record("Received \(error)", sourceLocation: sourceLocation)
            }
        }
    }
}

private func decodeUnkeyedValue<T>(
    in input: String,
    _ body: (inout AnyUnkeyedDecodingContainer) throws -> T,
) throws(DecodingError) -> T {
    let options = JSONDecoder.Options()
    return try withUnsafePointer(to: options) { options throws(DecodingError) in
        try withReader(input) { reader throws(DecodingError) in
            try withUnsafeMutablePointer(to: &reader) { pointer throws(DecodingError) in
                var parser = JSONParser(reader: pointer, options: options)
                var container = try parser.container()
                do {
                    return try body(&container)
                } catch let error as DecodingError {
                    throw error
                } catch {
                    throw .dataCorrupted(
                        .init(codingPath: .init(), debugDescription: "Unexpected error: \(error)"))
                }
            }
        }
    }
}

private func unkeyedDecodingErrorCase(
    _ name: String,
    input: String,
    expecting failure: UnkeyedDecodingFailure,
    sourceLocation: SourceLocation = #_sourceLocation,
    _ decode: @escaping @Sendable (inout AnyUnkeyedDecodingContainer) throws -> Void,
) -> UnkeyedDecodingCase {
    UnkeyedDecodingCase(name) {
        do {
            try decodeUnkeyedValue(in: input, decode)
            Issue.record(
                "Expected \(failure), but decoding succeeded",
                sourceLocation: sourceLocation,
            )
        } catch let error as DecodingError {
            #expect(
                failure.matches(error),
                "Expected \(failure), received \(error)",
                sourceLocation: sourceLocation,
            )
        } catch {
            Issue.record("Expected \(failure), received \(error)", sourceLocation: sourceLocation)
        }
    }
}

private struct DecodableInt: Decodable, Equatable {
    var value: Int

    init(value: Int) {
        self.value = value
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self.value = try decoder.decode(Int.self)
    }
}

// MARK: - Cases

private let testCases = [
    UnkeyedDecodingCase("single type") {
        let input = #"[42]"#
        let result = try decodeUnkeyedValue(in: input) { container in
            var first: Int?
            while let field = try container.nextField() {
                switch field.index {
                case 0:
                    first = try container.decodeField(field, as: Int.self)
                default:
                    try container.skipField(field)
                }
            }
            return try first.orDataCorrupted()
        }
        #expect(result == 42)
    },

    UnkeyedDecodingCase("multiple types") {
        let input = #"[1, "text", true, 2.5]"#
        let result = try decodeUnkeyedValue(in: input) { container in
            var a: Int?
            var b: String?
            var c: Bool?
            var d: Double?
            while let field = try container.nextField() {
                switch field.index {
                case 0:
                    a = try container.decodeField(field, as: Int.self)
                case 1:
                    b = try container.decodeField(field, as: String.self)
                case 2:
                    c = try container.decodeField(field, as: Bool.self)
                case 3:
                    d = try container.decodeField(field, as: Double.self)
                default:
                    try container.skipField(field)
                }
            }
            return (
                try a.orDataCorrupted(),
                try b.orDataCorrupted(),
                try c.orDataCorrupted(),
                try d.orDataCorrupted(),
            )
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
        #expect(result.2 == true)
        #expect(result.3 == 2.5)
    },

    UnkeyedDecodingCase("JSON5") {
        let input = #"""
            [
                // line comment
                1,
                /* block comment */
                "text",
            ]
            """#
        let result = try decodeUnkeyedValue(in: input) { container in
            var a: Int?
            var b: String?
            while let field = try container.nextField() {
                switch field.index {
                case 0:
                    a = try container.decodeField(field, as: Int.self)
                case 1:
                    b = try container.decodeField(field, as: String.self)
                default:
                    try container.skipField(field)
                }
            }
            return (try a.orDataCorrupted(), try b.orDataCorrupted())
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
    },

    UnkeyedDecodingCase("collections") {
        let input = #"[ [ 1 , 2 , 3 ] , [ 4 ] ]"#
        let result = try decodeUnkeyedValue(in: input) { container in
            var a: [Int]?
            var b: [Int]?
            while let field = try container.nextField() {
                switch field.index {
                case 0:
                    a = try container.decodeField(field, as: [Int].self)
                case 1:
                    b = try container.decodeField(field, as: [Int].self)
                default:
                    try container.skipField(field)
                }
            }
            return (try a.orDataCorrupted(), try b.orDataCorrupted())
        }
        #expect(result.0 == [1, 2, 3])
        #expect(result.1 == [4])
    },

    UnkeyedDecodingCase("skips elements that are not decoded") {
        let input = #"[1, "ignored", {"nested": true}]"#
        let result = try decodeUnkeyedValue(in: input) { container in
            var first: Int?
            while let field = try container.nextField() {
                switch field.index {
                case 0:
                    first = try container.decodeField(field, as: Int.self)
                default:
                    try container.skipField(field)
                }
            }
            return try first.orDataCorrupted()
        }
        #expect(result == 1)
    },

    UnkeyedDecodingCase("skips a field with skipField") {
        let input = #"[1, "ignored", 3]"#
        let result = try decodeUnkeyedValue(in: input) { container in
            var values: [Int] = []
            while let field = try container.nextField() {
                // Every field must be passed to decodeField or skipField,
                // otherwise its debug token traps when it goes out of scope.
                if field.index != 1 {
                    values.append(try container.decodeField(field, as: Int.self))
                } else {
                    try container.skipField(field)
                }
            }
            return values
        }
        #expect(result == [1, 3])
    },

    UnkeyedDecodingCase("decodes nested Decodable values") {
        let input = #"[7]"#
        let result = try decodeUnkeyedValue(in: input) { container in
            var first: DecodableInt?
            while let field = try container.nextField() {
                switch field.index {
                case 0:
                    first = try container.decodeField(field, as: DecodableInt.self)
                default:
                    try container.skipField(field)
                }
            }
            return try first.orDataCorrupted()
        }
        #expect(result == DecodableInt(value: 7))
    },

    // MARK: Errors

    unkeyedDecodingErrorCase(
        "type mismatch",
        input: #"[1, "text"]"#,
        expecting: .typeMismatch(expected: "Int"),
    ) { container in
        var values: [Int] = []
        while let field = try container.nextField() {
            values.append(try container.decodeField(field, as: Int.self))
        }
    },

    unkeyedDecodingErrorCase(
        "malformed array",
        input: #"[1, 2"#,
        expecting: .dataCorrupted,
    ) { container in
        var values: [Int] = []
        while let field = try container.nextField() {
            values.append(try container.decodeField(field, as: Int.self))
        }
    },

    unkeyedDecodingErrorCase(
        "non-array input",
        input: #"1"#,
        expecting: .dataCorrupted,
    ) { container in
        var values: [Int] = []
        while let field = try container.nextField() {
            values.append(try container.decodeField(field, as: Int.self))
        }
    },

    unkeyedDecodingErrorCase(
        "empty array",
        input: #"[]"#,
        expecting: .dataCorrupted,
    ) { container in
        var first: Int?
        while let field = try container.nextField() {
            first = try container.decodeField(field, as: Int.self)
        }
        _ = try first.orDataCorrupted()
    },
]

@Test(arguments: testCases)
private func `test unkeyed field decode`(_ testCase: UnkeyedDecodingCase) {
    testCase.verify()
}

@Test
private func `unkeyed type mismatch reports the element index in the coding path`() {
    do {
        _ = try decodeUnkeyedValue(in: #"[1, "text"]"#) { container in
            var values: [Int] = []
            while let field = try container.nextField() {
                values.append(try container.decodeField(field, as: Int.self))
            }
            return values
        }
        Issue.record("Expected typeMismatch")
    } catch {
        guard case .typeMismatch(let type, let context) = error, type == Int.self else {
            Issue.record("Expected typeMismatch, received \(error)")
            return
        }
        #expect(context.codingPath.components == [.index(1)])
    }
}

@Test
private func `unkeyed codingPath appending index returns the element path`() throws {
    let result = try decodeUnkeyedValue(in: #"["x"]"#) { container in
        var first: String?
        while let field = try container.nextField() {
            #expect(field.index == 0)
            #expect(container.codingPath(appending: field.index).components == [.index(0)])
            first = try container.decodeField(field, as: String.self)
        }
        return try first.orDataCorrupted()
    }
    #expect(result == "x")
}
