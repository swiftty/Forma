import Foundation
import Testing
@testable import FormaCore
@testable import FormaJSON

private enum FieldKey: String, CodingKey {
    case name
    case age
    case nickname
    case child
    case extra
}

private enum NumericKey: Int, CodingKey {
    case one = 1
    case two = 2
}

private struct FieldRecord: Decodable, Equatable {
    var name: String
    var age: Int
    var nickname: String?

    init(name: String, age: Int, nickname: String? = nil) {
        self.name = name
        self.age = age
        self.nickname = nickname
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: FieldKey.self)

        var name: String?
        var age: Int?
        var nickname: String??
        while let field = container.nextField() {
            switch field.key {
            case .name:
                name = try container.decodeField(field, as: String.self)
            case .age:
                age = try container.decodeField(field, as: Int.self)
            case .nickname:
                nickname = try container.decodeField(field, as: String?.self)
            case nil:
                try container.skipField(field)
            case .child, .extra:
                try container.skipField(field)
            }
        }

        self.name = try name.orDataCorrupted()
        self.age = try age.orDataCorrupted()
        self.nickname = nickname ?? nil
    }
}

private struct NumericRecord: Decodable, Equatable {
    var one: Int

    init(one: Int) {
        self.one = one
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: NumericKey.self)
        var one: Int?
        while let field = container.nextField() {
            switch field.key {
            case .one:
                one = try container.decodeField(field, as: Int.self)
            case .two, nil:
                try container.skipField(field)
            }
        }
        self.one = try one.orDataCorrupted()
    }
}

private enum SnakeKey: String, CodingKey {
    case userName
    case child
}

private struct SnakeRecord: Decodable, Equatable {
    var userName: String
    var child: FieldRecord?

    init(userName: String, child: FieldRecord?) {
        self.userName = userName
        self.child = child
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: SnakeKey.self)
        var userName: String?
        var child: FieldRecord?
        while let field = container.nextField() {
            switch field.key {
            case .userName:
                userName = try container.decodeField(field, as: String.self)
            case .child:
                child = try container.decodeField(field, as: FieldRecord?.self)
            case nil:
                try container.skipField(field)
            }
        }
        self.userName = try userName.orDataCorrupted()
        self.child = child
    }
}

private struct FieldContext: ~Copyable {
    var factor: Int
    var count = 0

    mutating func next() -> Int {
        defer { count += 1 }
        return factor + count
    }
}

private struct ContextualFieldRecord: Decodable, Equatable {
    typealias DecodingContext = FieldContext

    var first: Int
    var second: Int

    init(from decoder: inout some Decoder & ~Escapable, context: inout FieldContext) throws(DecodingError) {
        var container = try decoder.container(keyedBy: FieldKey.self)
        var first: Int?
        var second: Int?
        while let field = container.nextField() {
            switch field.key {
            case .name:
                let value = try container.decodeField(field, as: Int.self)
                first = value * context.next()
            case .age:
                let value = try container.decodeField(field, as: Int.self, with: &context)
                second = value * context.next()
            case nil:
                try container.skipField(field)
            case .nickname, .child, .extra:
                try container.skipField(field)
            }
        }
        self.first = try first.orDataCorrupted()
        self.second = try second.orDataCorrupted()
    }
}

private enum ShapeKind: String, Decodable {
    case circle
}

private enum FieldShape: Decodable, Equatable {
    case circle(radius: Double)

    private enum CodingKeys: String, CodingKey {
        case type
        case radius
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: CodingKeys.self)
        self = try container.decode(ShapeKind.self, forKey: .type) {
            type, payload throws(DecodingError) -> FieldShape in
            switch type {
            case .circle:
                var radius: Double?
                while let field = payload.nextField() {
                    switch field.key {
                    case .radius:
                        radius = try payload.decodeField(field, as: Double.self)
                    case .type, nil:
                        try payload.skipField(field)
                    }
                }
                return .circle(radius: try radius.orDataCorrupted())
            }
        }
    }
}

private struct PassthroughKey: CodingKey {
    var stringValue: String
    var intValue: Int?

    init(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = Int(stringValue)
    }

    init?(intValue: Int) {
        self.intValue = intValue
        self.stringValue = "\(intValue)"
    }
}

private func data(_ json: String) -> Data {
    Data(json.utf8)
}

@Test
private func `field loop decodes required optional and skips unknown fields`() throws {
    let value = try JSONDecoder().decode(
        FieldRecord.self,
        from: data(
            #"""
            {
                "unknown": { "nested": [1, 2] },
                "name": "swift",
                "age": 42,
                "nickname": null,
                "extra": true
            }
            """#
        ),
    )
    #expect(value == FieldRecord(name: "swift", age: 42, nickname: nil))

    let missingOptional = try JSONDecoder().decode(
        FieldRecord.self,
        from: data(#"{"name": "swift", "age": 1}"#),
    )
    #expect(missingOptional.nickname == nil)
}

@Test
private func `field loop duplicate keys keep the last value`() throws {
    let value = try JSONDecoder().decode(
        FieldRecord.self,
        from: data(#"{"name": "first", "name": "last", "age": 1, "age": 2}"#),
    )
    #expect(value == FieldRecord(name: "last", age: 2))
}

@Test
private func `field loop missing required value throws dataCorrupted`() {
    do {
        _ = try JSONDecoder().decode(FieldRecord.self, from: data(#"{"name": "swift"}"#))
        Issue.record("Expected dataCorrupted")
    } catch {
        guard case .dataCorrupted(let context) = error else {
            Issue.record("Expected dataCorrupted, received \(error)")
            return
        }
        #expect(context.codingPath.components.isEmpty)
        #expect(context.debugDescription == "Missing required field")
    }
}

@Test
private func `field loop reports coding path on type mismatch`() {
    do {
        _ = try JSONDecoder().decode(
            FieldRecord.self,
            from: data(#"{"name": "swift", "age": "wrong"}"#),
        )
        Issue.record("Expected typeMismatch")
    } catch {
        guard case .typeMismatch(let type, let context) = error, type == Int.self else {
            Issue.record("Expected typeMismatch, received \(error)")
            return
        }
        #expect(context.codingPath.components.count == 1)
        guard case .stringKey("age") = context.codingPath.components[0] else {
            Issue.record("Unexpected coding path \(context.codingPath.description)")
            return
        }
    }
}

@Test
private func `field loop supports integer keys`() throws {
    #expect(try JSONDecoder().decode(NumericRecord.self, from: data(#"{"1": 7, "2": 8}"#)) == NumericRecord(one: 7))
}

@Test
private func `field loop applies key decoding strategies at every level`() throws {
    let options = JSONDecoder.Options(
        keyDecodingStrategy: .convertFromSnakeCase
    )
    let snake = try JSONDecoder(options: options).decode(
        SnakeRecord.self,
        from: data(#"{"user_name": "swift", "child": {"name": "child", "age": 3}}"#),
    )
    #expect(
        snake
            == SnakeRecord(
                userName: "swift",
                child: FieldRecord(name: "child", age: 3),
            )
    )

    let customOptions = JSONDecoder.Options(
        keyDecodingStrategy: .custom { path in
            guard case .stringKey(let value) = path.components.last else {
                return PassthroughKey(stringValue: "")
            }
            return PassthroughKey(stringValue: value)
        }
    )
    let custom = try JSONDecoder(options: customOptions).decode(
        SnakeRecord.self,
        from: data(#"{"userName": "swift", "child": {"name": "child", "age": 3}}"#),
    )
    #expect(
        custom
            == SnakeRecord(
                userName: "swift",
                child: FieldRecord(name: "child", age: 3),
            )
    )
}

@Test
private func `field loop mutates context across fields`() throws {
    var context = FieldContext(factor: 10)
    let value = try JSONDecoder().decode(
        ContextualFieldRecord.self,
        from: data(#"{"name": 2, "age": 3}"#),
        with: &context,
    )
    #expect(value.first == 20)
    #expect(value.second == 33)
    #expect(context.count == 2)
}

@Test
private func `field loop works in discriminated payloads`() throws {
    #expect(
        try JSONDecoder().decode(
            FieldShape.self,
            from: data(#"{"radius": 1, "extra": 1, "radius": 2.5, "type": "circle"}"#),
        ) == .circle(radius: 2.5)
    )
}
