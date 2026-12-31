import CoreGraphics
import Testing
@testable import FormaCore
@testable import FormaJSON

private enum Key: String, CodingKey {
    case a
    case b
    case c
    case d
    case e
}

private enum IntKey: Int, CodingKey {
    case one = 1
    case two = 2
}

private struct DecodableObject: Decodable, Equatable {
    var a: Int
    var b: String
    var d: [DecodableObject]

    init(a: Int, b: String, d: [DecodableObject]) {
        self.a = a
        self.b = b
        self.d = d
    }

    init() {
        self.a = 0
        self.b = ""
        self.d = []
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: Key.self)

        var a: Int?
        var b: String?
        var d: [DecodableObject]?
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                a = try container.decodeField(field, as: Int.self)
            case .b:
                b = try container.decodeField(field, as: String.self)
            case .d:
                d = try container.decodeField(field, as: [DecodableObject].self)
            case .c, .e, nil:
                try container.skipField(field)
            }
        }

        self.init(a: try a.orDataCorrupted(), b: try b.orDataCorrupted(), d: try d.orDataCorrupted())
    }
}

/// A nested object carrying a single integer under `.b`.
private struct NestedBRecord: Decodable {
    var b: Int

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: Key.self)

        var b: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .b:
                b = try container.decodeField(field, as: Int.self)
            case .a, .c, .d, .e, nil:
                try container.skipField(field)
            }
        }

        self.b = try b.orDataCorrupted()
    }
}

/// A nested object carrying `.a` and `.d`.
private struct NestedADRecord: Decodable {
    var a: Int
    var d: [DecodableObject]

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: Key.self)

        var a: Int?
        var d: [DecodableObject]?
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                a = try container.decodeField(field, as: Int.self)
            case .d:
                d = try container.decodeField(field, as: [DecodableObject].self)
            case .b, .c, .e, nil:
                try container.skipField(field)
            }
        }

        self.a = try a.orDataCorrupted()
        self.d = try d.orDataCorrupted()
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

private struct IntDictionary: Decodable, Equatable {
    var values: [String: Int]

    init(values: [String: Int]) {
        self.values = values
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self.values = try decoder.decode([String: Int].self)
    }
}

private struct NestedIntDictionary: Decodable, Equatable {
    var values: [String: IntDictionary]

    init(values: [String: IntDictionary]) {
        self.values = values
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        self.values = try decoder.decode([String: IntDictionary].self)
    }
}

private func decodeKeyedValue<Key: CodingKey, T>(
    keyedBy type: Key.Type,
    in input: String,
    _ body: (inout AnyKeyedDecodingContainer<Key>) throws -> T,
) throws(DecodingError) -> T {
    let options = JSONDecoder.Options()
    return try withUnsafePointer(to: options) { options throws(DecodingError) in
        try withReader(input) { reader throws(DecodingError) in
            try withUnsafeMutablePointer(to: &reader) { pointer throws(DecodingError) in
                var parser = JSONParser(reader: pointer, options: options)
                return try parser.container(keyedBy: type) {
                    (container: inout AnyKeyedDecodingContainer<Key>) throws(DecodingError) -> T in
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
}

private func decodeKeyedValue<T>(
    in input: String,
    _ body: (inout AnyKeyedDecodingContainer<Key>) throws -> T,
) throws(DecodingError) -> T {
    try decodeKeyedValue(keyedBy: Key.self, in: input, body)
}

// MARK: - Cases

/// One keyed-decoding case. Decoding and its assertions live in `verify` so that
/// cases with different decoded shapes can share a single parameterized test.
private struct KeyedDecodingCase: Sendable, CustomTestStringConvertible {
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

private enum KeyedDecodingFailure: Sendable, CustomStringConvertible {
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

private func keyedDecodingErrorCase(
    _ name: String,
    input: String,
    expecting failure: KeyedDecodingFailure,
    sourceLocation: SourceLocation = #_sourceLocation,
    _ decode: @escaping @Sendable (inout AnyKeyedDecodingContainer<Key>) throws -> Void,
) -> KeyedDecodingCase {
    KeyedDecodingCase(name) {
        do {
            try decodeKeyedValue(in: input, decode)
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

private let testCases = [
    // MARK: Variadic decode

    KeyedDecodingCase("multiple types") {
        let input = #"{"a": 1, "b": "text", "c": true, "d": 2.5}"#
        let result = try decodeKeyedValue(in: input) { container in
            var a: Int?
            var b: String?
            var c: Bool?
            var d: Double?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: Int.self)
                case .b:
                    b = try container.decodeField(field, as: String.self)
                case .c:
                    c = try container.decodeField(field, as: Bool.self)
                case .d:
                    d = try container.decodeField(field, as: Double.self)
                case .e, nil:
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

    KeyedDecodingCase("single type") {
        let result = try decodeKeyedValue(in: #"{"a": 42}"#) { container in
            var a: Int?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: Int.self)
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(result == 42)
    },

    KeyedDecodingCase("results follow declared order, not JSON order") {
        let input = #"{"d": 4.5, "c": true, "b": "text", "a": 1}"#
        let result = try decodeKeyedValue(in: input) { container in
            var a: Int?
            var b: String?
            var c: Bool?
            var d: Double?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: Int.self)
                case .b:
                    b = try container.decodeField(field, as: String.self)
                case .c:
                    c = try container.decodeField(field, as: Bool.self)
                case .d:
                    d = try container.decodeField(field, as: Double.self)
                case .e, nil:
                    try container.skipField(field)
                }
            }
            return
                "\(try a.orDataCorrupted())-\(try b.orDataCorrupted())-\(try c.orDataCorrupted())-\(try d.orDataCorrupted())"
        }
        #expect(result == "1-text-true-4.5")
    },

    KeyedDecodingCase("skips unknown keys") {
        let input = #"""
            {
                "unknown": { "nested": [1, 2, { "x": "y" }] },
                "a": 1,
                "alsoUnknown": [true, null],
                "b": "text"
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var a: Int?
            var b: String?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: Int.self)
                case .b:
                    b = try container.decodeField(field, as: String.self)
                case .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return (try a.orDataCorrupted(), try b.orDataCorrupted())
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
    },

    KeyedDecodingCase("collections") {
        let input = #"""
            {
                "a": [1, 2, 3],
                "b": { "x": 4, "y": 5 },
                "c": null
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var a: [Int]?
            var b: [String: Int]?
            var c: Int??
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: [Int].self)
                case .b:
                    b = try container.decodeField(field, as: [String: Int].self)
                case .c:
                    c = try container.decodeField(field, as: Int?.self)
                case .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return (try a.orDataCorrupted(), try b.orDataCorrupted(), c ?? nil)
        }
        #expect(result.0 == [1, 2, 3])
        #expect(result.1 == ["x": 4, "y": 5])
        #expect(result.2 == nil)
    },

    KeyedDecodingCase("nested keyed container") {
        let input = #"{"a": {"b": 7, "c": "ignored"}, "b": "outer"}"#
        let result = try decodeKeyedValue(in: input) { container in
            var a: NestedBRecord?
            var b: String?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: NestedBRecord.self)
                case .b:
                    b = try container.decodeField(field, as: String.self)
                case .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return (try a.orDataCorrupted().b, try b.orDataCorrupted())
        }
        #expect(result.0 == 7)
        #expect(result.1 == "outer")
    },

    KeyedDecodingCase("JSONDecodable value") {
        let result = try decodeKeyedValue(in: #"{"a": -123}"#) { container in
            var a: DecodableInt?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: DecodableInt.self)
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(result == DecodableInt(value: -123))
    },

    KeyedDecodingCase("JSON5") {
        let input = #"""
            {
                // line comment
                'a': 1,
                /* block comment */
                "b": "text",
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var a: Int?
            var b: String?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: Int.self)
                case .b:
                    b = try container.decodeField(field, as: String.self)
                case .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return (try a.orDataCorrupted(), try b.orDataCorrupted())
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
    },

    KeyedDecodingCase("duplicate key keeps the last value") {
        let result = try decodeKeyedValue(in: #"{"a": 1, "a": 2}"#) { container in
            var a: Int?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: Int.self)
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(result == 2)
    },

    // MARK: DecodableObject

    KeyedDecodingCase("DecodableObject") {
        let input = #"{"a": {"a": 1, "b": "text", "d": []}}"#
        let result = try decodeKeyedValue(in: input) { container in
            var a: DecodableObject?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: DecodableObject.self)
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(result == DecodableObject(a: 1, b: "text", d: []))
    },

    KeyedDecodingCase("recursive DecodableObject") {
        let input = #"""
            {
                "a": {
                    "a": 1,
                    "b": "root",
                    "d": [
                        {
                            "a": 2,
                            "b": "child",
                            "d": [
                                { "a": 3, "b": "grandchild", "d": [] }
                            ]
                        },
                        { "a": 4, "b": "child2", "d": [] }
                    ]
                }
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var a: DecodableObject?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: DecodableObject.self)
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(
            result
                == DecodableObject(
                    a: 1, b: "root",
                    d: [
                        DecodableObject(
                            a: 2, b: "child",
                            d: [
                                DecodableObject(a: 3, b: "grandchild", d: [])
                            ], ),
                        DecodableObject(a: 4, b: "child2", d: []),
                    ], ))
    },

    KeyedDecodingCase("array of DecodableObject") {
        let input = #"""
            {
                "d": [
                    { "a": 1, "b": "one", "d": [] },
                    {
                        "a": 2,
                        "b": "two",
                        "d": [ { "a": 3, "b": "three", "d": [] } ]
                    }
                ]
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var d: [DecodableObject]?
            while let field = try container.nextField() {
                switch field.key {
                case .d:
                    d = try container.decodeField(field, as: [DecodableObject].self)
                case .a, .b, .c, .e, nil:
                    try container.skipField(field)
                }
            }
            return try d.orDataCorrupted()
        }
        #expect(
            result == [
                DecodableObject(a: 1, b: "one", d: []),
                DecodableObject(
                    a: 2, b: "two",
                    d: [
                        DecodableObject(a: 3, b: "three", d: [])
                    ], ),
            ])
    },

    KeyedDecodingCase("dictionary of DecodableObject") {
        let input = #"""
            {
                "d": {
                    "first": { "a": 1, "b": "one", "d": [] },
                    "second": {
                        "a": 2,
                        "b": "two",
                        "d": [ { "a": 3, "b": "three", "d": [] } ]
                    }
                }
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var d: [String: DecodableObject]?
            while let field = try container.nextField() {
                switch field.key {
                case .d:
                    d = try container.decodeField(field, as: [String: DecodableObject].self)
                case .a, .b, .c, .e, nil:
                    try container.skipField(field)
                }
            }
            return try d.orDataCorrupted()
        }
        #expect(
            result == [
                "first": DecodableObject(a: 1, b: "one", d: []),
                "second": DecodableObject(
                    a: 2, b: "two",
                    d: [
                        DecodableObject(a: 3, b: "three", d: [])
                    ], ),
            ])
    },

    KeyedDecodingCase("optional DecodableObject") {
        let input = #"""
            {
                "a": null,
                "b": { "a": 5, "b": "value", "d": [] }
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var a: DecodableObject??
            var b: DecodableObject??
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: DecodableObject?.self)
                case .b:
                    b = try container.decodeField(field, as: DecodableObject?.self)
                case .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return (a ?? nil, b ?? nil)
        }
        #expect(result.0 == nil)
        #expect(result.1 == DecodableObject(a: 5, b: "value", d: []))
    },

    KeyedDecodingCase("nested keyed container with DecodableObject") {
        let input = #"""
            {
                "a": {
                    "a": 10,
                    "b": "ignored",
                    "d": [ { "a": 11, "b": "deep", "d": [] } ]
                },
                "b": "outer"
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var nested: NestedADRecord?
            var b: String?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    nested = try container.decodeField(field, as: NestedADRecord.self)
                case .b:
                    b = try container.decodeField(field, as: String.self)
                case .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            let record = try nested.orDataCorrupted()
            return (record.a, record.d, try b.orDataCorrupted())
        }
        #expect(result.0 == 10)
        #expect(result.1 == [DecodableObject(a: 11, b: "deep", d: [])])
        #expect(result.2 == "outer")
    },

    KeyedDecodingCase("duplicate DecodableObject keeps the last value") {
        let input = #"""
            {
                "a": { "a": 1, "b": "first", "d": [] },
                "a": {
                    "a": 2,
                    "b": "second",
                    "d": [ { "a": 3, "b": "nested", "d": [] } ]
                }
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var a: DecodableObject?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: DecodableObject.self)
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(
            result
                == DecodableObject(
                    a: 2, b: "second",
                    d: [
                        DecodableObject(a: 3, b: "nested", d: [])
                    ], ))
    },

    // MARK: ValueDecoder overloads

    KeyedDecodingCase("primitive types") {
        let input = #"{"a": 1, "b": -2, "c": 3, "d": 1.5, "e": true}"#
        let result = try decodeKeyedValue(in: input) { container in
            var a: Int8?
            var b: Int16?
            var c: UInt8?
            var d: Float16?
            var e: Bool?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: Int8.self)
                case .b:
                    b = try container.decodeField(field, as: Int16.self)
                case .c:
                    c = try container.decodeField(field, as: UInt8.self)
                case .d:
                    d = try container.decodeField(field, as: Float16.self)
                case .e:
                    e = try container.decodeField(field, as: Bool.self)
                case nil:
                    try container.skipField(field)
                }
            }
            return (
                try a.orDataCorrupted(),
                try b.orDataCorrupted(),
                try c.orDataCorrupted(),
                try d.orDataCorrupted(),
                try e.orDataCorrupted(),
            )
        }
        #expect(result.0 == 1)
        #expect(result.1 == -2)
        #expect(result.2 == 3)
        #expect(result.3 == 1.5)
        #expect(result.4 == true)
    },

    KeyedDecodingCase("KeyValuePairs") {
        let result = try decodeKeyedValue(in: #"{"a": {"x": 1, "y": 2}}"#) { container in
            var a: KeyValuePairs<String, Int>?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: KeyValuePairs<String, Int>.self)
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(result.map(\.0) == ["x", "y"])
        #expect(result.map(\.1) == [1, 2])
    },

    KeyedDecodingCase("InlineArray") {
        let result = try decodeKeyedValue(in: #"{"a": [1, 2, 3]}"#) { container in
            var a: InlineArray<3, Int>?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: InlineArray<3, Int>.self)
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(result.count == 3)
        #expect(result[0] == 1)
        #expect(result[1] == 2)
        #expect(result[2] == 3)
    },

    KeyedDecodingCase("InlineArray of DecodableObject") {
        let input = #"""
            {
                "d": [
                    { "a": 1, "b": "one", "d": [] },
                    { "a": 2, "b": "two", "d": [ { "a": 3, "b": "three", "d": [] } ] }
                ]
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var d: InlineArray<2, DecodableObject>?
            while let field = try container.nextField() {
                switch field.key {
                case .d:
                    d = try container.decodeField(field, as: InlineArray<2, DecodableObject>.self)
                case .a, .b, .c, .e, nil:
                    try container.skipField(field)
                }
            }
            return try d.orDataCorrupted()
        }
        #expect(result[0] == DecodableObject(a: 1, b: "one", d: []))
        #expect(
            result[1]
                == DecodableObject(
                    a: 2, b: "two",
                    d: [
                        DecodableObject(a: 3, b: "three", d: [])
                    ], ))
    },

    KeyedDecodingCase("Int-keyed dictionary") {
        let input = #"""
            {
                "a": {
                    "1": { "a": 1, "b": "one", "d": [] },
                    "2": {
                        "a": 2,
                        "b": "two",
                        "d": [ { "a": 3, "b": "three", "d": [] } ]
                    }
                }
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var a: [Int: DecodableObject]?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: [Int: DecodableObject].self)
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(
            result == [
                1: DecodableObject(a: 1, b: "one", d: []),
                2: DecodableObject(
                    a: 2, b: "two",
                    d: [
                        DecodableObject(a: 3, b: "three", d: [])
                    ], ),
            ])
    },

    KeyedDecodingCase("Int raw value coding keys") {
        let result = try decodeKeyedValue(
            keyedBy: IntKey.self,
            in: #"{"one": "one", "two": "two"}"#,
        ) { container in
            var one: String?
            var two: String?
            while let field = try container.nextField() {
                switch field.key {
                case .one:
                    one = try container.decodeField(field, as: String.self)
                case .two:
                    two = try container.decodeField(field, as: String.self)
                case nil:
                    try container.skipField(field)
                }
            }
            return (try one.orDataCorrupted(), try two.orDataCorrupted())
        }
        #expect(result.0 == "one")
        #expect(result.1 == "two")
    },

    KeyedDecodingCase("custom value decoder") {
        let result = try decodeKeyedValue(in: #"{"a": 21}"#) { container in
            var a: Int?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: Int.self) * 2
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(result == 42)
    },

    KeyedDecodingCase("escaped key names") {
        let result = try decodeKeyedValue(in: #"{"\u0061": 1, "\u0062": "text"}"#) { container in
            var a: Int?
            var b: String?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: Int.self)
                case .b:
                    b = try container.decodeField(field, as: String.self)
                case .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return (try a.orDataCorrupted(), try b.orDataCorrupted())
        }
        #expect(result.0 == 1)
        #expect(result.1 == "text")
    },

    KeyedDecodingCase("empty object") {
        let result = try decodeKeyedValue(in: "{}") { container in
            while let field = try container.nextField() {
                try container.skipField(field)
            }
            return 42
        }
        #expect(result == 42)
    },

    KeyedDecodingCase("skips every unknown value kind") {
        let input = #"""
            {
                "unknownString": "text",
                "unknownNumber": 1,
                "unknownBool": true,
                "unknownNull": null,
                "unknownObject": { "nested": { "deep": [1, 2, 3] } },
                "unknownArray": [ [1], { "x": "y" } ],
                "a": 1
            }
            """#
        let result = try decodeKeyedValue(in: input) { container in
            var a: Int?
            while let field = try container.nextField() {
                switch field.key {
                case .a:
                    a = try container.decodeField(field, as: Int.self)
                case .b, .c, .d, .e, nil:
                    try container.skipField(field)
                }
            }
            return try a.orDataCorrupted()
        }
        #expect(result == 1)
    },

    // MARK: Errors

    keyedDecodingErrorCase(
        "type mismatch",
        input: #"{"a": 1, "b": 2}"#,
        expecting: .typeMismatch(expected: "String"),
    ) { container in
        var a: Int?
        var b: String?
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                a = try container.decodeField(field, as: Int.self)
            case .b:
                b = try container.decodeField(field, as: String.self)
            case .c, .d, .e, nil:
                try container.skipField(field)
            }
        }
        _ = try a.orDataCorrupted()
        _ = try b.orDataCorrupted()
    },

    keyedDecodingErrorCase(
        "malformed object",
        input: #"{"a": 1 "b": 2}"#,
        expecting: .dataCorrupted,
    ) { container in
        var a: Int?
        var b: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                a = try container.decodeField(field, as: Int.self)
            case .b:
                b = try container.decodeField(field, as: Int.self)
            case .c, .d, .e, nil:
                try container.skipField(field)
            }
        }
        _ = try a.orDataCorrupted()
        _ = try b.orDataCorrupted()
    },

    keyedDecodingErrorCase(
        "empty object",
        input: #"{}"#,
        expecting: .dataCorrupted,
    ) { container in
        var a: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                a = try container.decodeField(field, as: Int.self)
            case .b, .c, .d, .e, nil:
                try container.skipField(field)
            }
        }
        _ = try a.orDataCorrupted()
    },

    keyedDecodingErrorCase(
        "non-object input",
        input: "[1, 2]",
        expecting: .dataCorrupted,
    ) { container in
        var a: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                a = try container.decodeField(field, as: Int.self)
            case .b, .c, .d, .e, nil:
                try container.skipField(field)
            }
        }
        _ = try a.orDataCorrupted()
    },

    keyedDecodingErrorCase(
        "non-string key",
        input: #"{1: 2}"#,
        expecting: .typeMismatch(expected: "String"),
    ) { container in
        var a: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                a = try container.decodeField(field, as: Int.self)
            case .b, .c, .d, .e, nil:
                try container.skipField(field)
            }
        }
        _ = try a.orDataCorrupted()
    },

    keyedDecodingErrorCase(
        "custom value decoder error propagates",
        input: #"{"a": 1}"#,
        expecting: .dataCorrupted,
    ) { container in
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                // The field must be consumed even when abandoning decoding
                // with a custom error, otherwise its token traps.
                try container.skipField(field)
                throw DecodingError.dataCorrupted(.init(codingPath: .init(), debugDescription: "custom failure"))
            case .b, .c, .d, .e, nil:
                try container.skipField(field)
            }
        }
    },

    keyedDecodingErrorCase(
        "InlineArray too short",
        input: #"{"a": [1, 2]}"#,
        expecting: .dataCorrupted,
    ) { container in
        var a: InlineArray<3, Int>?
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                a = try container.decodeField(field, as: InlineArray<3, Int>.self)
            case .b, .c, .d, .e, nil:
                try container.skipField(field)
            }
        }
        _ = try a.orDataCorrupted()
    },

    keyedDecodingErrorCase(
        "InlineArray too long",
        input: #"{"a": [1, 2, 3, 4]}"#,
        expecting: .dataCorrupted,
    ) { container in
        var a: InlineArray<3, Int>?
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                a = try container.decodeField(field, as: InlineArray<3, Int>.self)
            case .b, .c, .d, .e, nil:
                try container.skipField(field)
            }
        }
        _ = try a.orDataCorrupted()
    },
]

@Test(arguments: testCases)
private func `test keyed variadic decode`(_ testCase: KeyedDecodingCase) {
    testCase.verify()
}
