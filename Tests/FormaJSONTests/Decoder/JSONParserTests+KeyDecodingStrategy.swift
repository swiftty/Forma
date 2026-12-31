import Testing
@testable import FormaCore
@testable import FormaJSON

private enum StrategyKey: String, CodingKey {
    case oneTwoThree
    case single
    case alreadyCamel
    case oneTwo
    case outerValue
    case innerValue
    case outer
    case inner
}

/// A key whose raw string can be chosen at the call site.
private struct DynamicKey: CodingKey {
    var stringValue: String

    var intValue: Int? { nil }

    init(_ stringValue: String) {
        self.stringValue = stringValue
    }

    init?(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        return nil
    }
}

/// A nested object carrying a single integer under `.innerValue` or `.inner`.
private struct NestedIntRecord: Decodable {
    var value: Int

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: StrategyKey.self)

        var value: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .innerValue, .inner:
                value = try container.decodeField(field, as: Int.self)
            case .oneTwoThree, .single, .alreadyCamel, .oneTwo, .outerValue, .outer, nil:
                try container.skipField(field)
            }
        }

        self.value = try value.orDataCorrupted()
    }
}

private func decodeKeyedValue<Key: CodingKey, T>(
    keyedBy type: Key.Type,
    in input: String,
    options: JSONDecoder.Options,
    _ body: (inout AnyKeyedDecodingContainer<Key>) throws -> T,
) throws(DecodingError) -> T {
    try withUnsafePointer(to: options) { options throws(DecodingError) in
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
                            .init(
                                codingPath: .init(),
                                debugDescription: "Unexpected error: \(error)",
                            )
                        )
                    }
                }
            }
        }
    }
}

private func decodeStringIntDictionary(
    in input: String,
    options: JSONDecoder.Options,
) throws(DecodingError) -> [String: Int] {
    try withUnsafePointer(to: options) { options throws(DecodingError) in
        try withReader(input) { reader throws(DecodingError) in
            try withUnsafeMutablePointer(to: &reader) { pointer throws(DecodingError) in
                var parser = JSONParser(reader: pointer, options: options)
                return try parser.decode([String: Int].self)
            }
        }
    }
}

private func verifyDataCorrupted(
    sourceLocation: SourceLocation = #_sourceLocation,
    _ decode: () throws(DecodingError) -> Void,
) {
    do {
        try decode()
        Issue.record("Expected a data corruption error", sourceLocation: sourceLocation)
    } catch {
        guard case .dataCorrupted = error else {
            Issue.record(
                "Expected a data corruption error, received \(error)",
                sourceLocation: sourceLocation,
            )
            return
        }
    }
}

// MARK: - useDefaultKeys

@Test
private func `useDefaultKeys keeps snake case keys unchanged`() {
    let options = JSONDecoder.Options(keyDecodingStrategy: .useDefaultKeys)

    verifyDataCorrupted { () throws(DecodingError) -> Void in
        _ = try decodeKeyedValue(
            keyedBy: StrategyKey.self,
            in: #"{"one_two_three": 1}"#,
            options: options,
        ) { container in
            var oneTwoThree: Int?
            while let field = try container.nextField() {
                switch field.key {
                case .oneTwoThree:
                    oneTwoThree = try container.decodeField(field, as: Int.self)
                case .single, .alreadyCamel, .oneTwo, .outerValue, .innerValue, .outer, .inner, nil:
                    try container.skipField(field)
                }
            }
            return try oneTwoThree.orDataCorrupted()
        }
    }
}

@Test
private func `useDefaultKeys decodes keys as written`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .useDefaultKeys)

    let result = try decodeKeyedValue(
        keyedBy: StrategyKey.self,
        in: #"{"oneTwoThree": 1}"#,
        options: options,
    ) { container in
        var oneTwoThree: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .oneTwoThree:
                oneTwoThree = try container.decodeField(field, as: Int.self)
            case .single, .alreadyCamel, .oneTwo, .outerValue, .innerValue, .outer, .inner, nil:
                try container.skipField(field)
            }
        }
        return try oneTwoThree.orDataCorrupted()
    }

    #expect(result == 1)
}

// MARK: - convertFromSnakeCase

@Test
private func `convertFromSnakeCase converts keys to camel case`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)

    let result = try decodeKeyedValue(
        keyedBy: StrategyKey.self,
        in: #"{"one_two_three": 1, "single": 2, "alreadyCamel": 3}"#,
        options: options,
    ) { container in
        var oneTwoThree: Int?
        var single: Int?
        var alreadyCamel: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .oneTwoThree:
                oneTwoThree = try container.decodeField(field, as: Int.self)
            case .single:
                single = try container.decodeField(field, as: Int.self)
            case .alreadyCamel:
                alreadyCamel = try container.decodeField(field, as: Int.self)
            case .oneTwo, .outerValue, .innerValue, .outer, .inner, nil:
                try container.skipField(field)
            }
        }
        return (try oneTwoThree.orDataCorrupted(), try single.orDataCorrupted(), try alreadyCamel.orDataCorrupted())
    }

    #expect(result.0 == 1)
    #expect(result.1 == 2)
    #expect(result.2 == 3)
}

@Test
private func `convertFromSnakeCase preserves leading and trailing underscores`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)

    let result = try decodeKeyedValue(
        keyedBy: DynamicKey.self,
        in: #"{"_private_value_": 1, "__meta_data__": 2}"#,
        options: options,
    ) { container in
        var privateValue: Int?
        var metaValue: Int?
        while let field = try container.nextField() {
            switch field.key?.stringValue {
            case "_privateValue_":
                privateValue = try container.decodeField(field, as: Int.self)
            case "__metaData__":
                metaValue = try container.decodeField(field, as: Int.self)
            default:
                try container.skipField(field)
            }
        }
        return (try privateValue.orDataCorrupted(), try metaValue.orDataCorrupted())
    }

    #expect(result.0 == 1)
    #expect(result.1 == 2)
}

@Test
private func `convertFromSnakeCase applies at every nesting level`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)

    let result = try decodeKeyedValue(
        keyedBy: StrategyKey.self,
        in: #"{"outer_value": {"inner_value": 7}}"#,
        options: options,
    ) { container in
        var outerValue: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .outerValue:
                outerValue = try container.decodeField(field, as: NestedIntRecord.self).value
            case .oneTwoThree, .single, .alreadyCamel, .oneTwo, .innerValue, .outer, .inner, nil:
                try container.skipField(field)
            }
        }
        return try outerValue.orDataCorrupted()
    }

    #expect(result == 7)
}

@Test
private func `convertFromSnakeCase keeps the last value for keys that collide`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)

    let result = try decodeKeyedValue(
        keyedBy: StrategyKey.self,
        in: #"{"one_two": 1, "oneTwo": 2}"#,
        options: options,
    ) { container in
        var oneTwo: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .oneTwo:
                oneTwo = try container.decodeField(field, as: Int.self)
            case .oneTwoThree, .single, .alreadyCamel, .outerValue, .innerValue, .outer, .inner, nil:
                try container.skipField(field)
            }
        }
        return try oneTwo.orDataCorrupted()
    }

    #expect(result == 2)
}

@Test
private func `convertFromSnakeCase transforms dictionary keys`() throws {
    let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)

    let values = try decodeStringIntDictionary(
        in: #"{"one_two": 1, "three_four_five": 2, "_private_value_": 3}"#,
        options: options,
    )

    #expect(
        values == [
            "oneTwo": 1,
            "threeFourFive": 2,
            "_privateValue_": 3,
        ])
}

// MARK: - custom

@Test
private func `custom strategy receives the full coding path`() throws {
    let options = JSONDecoder.Options(
        keyDecodingStrategy: .custom { path in
            switch path.components {
            case [.stringKey("OUTER")]:
                return DynamicKey("outer")
            case [.stringKey("outer"), .stringKey("INNER")]:
                return DynamicKey("inner")
            default:
                return DynamicKey("unexpected")
            }
        })

    let result = try decodeKeyedValue(
        keyedBy: StrategyKey.self,
        in: #"{"OUTER": {"INNER": 1}}"#,
        options: options,
    ) { container in
        var outer: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .outer:
                outer = try container.decodeField(field, as: NestedIntRecord.self).value
            case .oneTwoThree, .single, .alreadyCamel, .oneTwo, .outerValue, .innerValue, .inner, nil:
                try container.skipField(field)
            }
        }
        return try outer.orDataCorrupted()
    }

    #expect(result == 1)
}

@Test
private func `custom strategy transforms dictionary keys`() throws {
    let options = JSONDecoder.Options(
        keyDecodingStrategy: .custom { path in
            guard case .stringKey(let rawKey) = path.components.last else {
                return DynamicKey("unexpected")
            }
            return DynamicKey(rawKey.uppercased())
        })

    let values = try decodeStringIntDictionary(
        in: #"{"one": 1, "two": 2}"#,
        options: options,
    )

    #expect(values == ["ONE": 1, "TWO": 2])
}
