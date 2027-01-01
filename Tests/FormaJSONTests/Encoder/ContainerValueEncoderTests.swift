import Foundation
import Testing
@testable import FormaCore
@testable import FormaJSON

private enum TestKeys: String, CodingKey {
    case first
    case second
}

private struct ForKeyRecord: Encodable {
    let id: Int
    let name: String

    private enum CodingKeys: String, CodingKey {
        case id
        case name
    }

    func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        var container = try encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.finish()
    }
}

/// Encodes `value` as the first element of an array, followed by a `null`
/// placeholder so the pack has two elements.
private func encoded<V>(_ value: ContainerValueEncoder<V, Void>) throws -> String {
    try withGenerator { generator throws(EncodingError) in
        var container = try generator.container()
        try container.encode(
            (
                (index: 0, value: value),
                (index: 1, value: ContainerValueEncoder<Void, Void>.encode { encoder throws(EncodingError) in
                    try encoder.encodeNil()
                }),
            )
        )
        try container.finish()
        return generator.string
    }
}

@Suite
struct ContainerValueEncoderTests {

    @Test
    func `test encode value for key`() throws {
        let data = try FormaJSON::JSONEncoder().encode(ForKeyRecord(id: 1, name: "swift"))
        #expect(data == Data(#"{"id":1,"name":"swift"}"#.utf8))
    }

    @Test
    func `test array`() throws {
        let value = ContainerValueEncoder<[Int], Void>.encode([1, 2, 3])
        #expect(try encoded(value) == #"[[1,2,3],null]"#)
    }

    @Test
    func `test inline array`() throws {
        let inline: InlineArray<3, Int> = [1, 2, 3]
        let value = ContainerValueEncoder<InlineArray<3, Int>, Void>.encode(inline)
        #expect(try encoded(value) == #"[[1,2,3],null]"#)
    }

    @Test
    func `test dictionary`() throws {
        let value = ContainerValueEncoder<[String: Int], Void>.encode(["a": 1])
        #expect(try encoded(value) == #"[{"a":1},null]"#)
    }

    @Test
    func `test key value pairs`() throws {
        let pairs: KeyValuePairs<String, Int> = ["a": 1, "b": 2]
        let value = ContainerValueEncoder<KeyValuePairs<String, Int>, Void>.encode(pairs)
        #expect(try encoded(value) == #"[{"a":1,"b":2},null]"#)
    }

    @Test
    func `test keyedBy body`() throws {
        let value = ContainerValueEncoder<Void, Void>.container(keyedBy: TestKeys.self) {
            container throws(EncodingError) in
            try container.encode(1, forKey: .first)
            try container.encode(2, forKey: .second)
        }
        #expect(try encoded(value) == #"[{"first":1,"second":2},null]"#)
    }

    @Test
    func `test unkeyed body`() throws {
        let value = ContainerValueEncoder<Void, Void>.container(body: { container throws(EncodingError) in
            try container.encode(
                (
                    (index: 0, value: .encode(1)),
                    (index: 1, value: .encode(2)),
                )
            )
        })
        #expect(try encoded(value) == #"[[1,2],null]"#)
    }

    @Test
    func `test encoder body`() throws {
        let value = ContainerValueEncoder<Void, Void>.encode { encoder throws(EncodingError) in
            try encoder.encode(42)
        }
        #expect(try encoded(value) == #"[42,null]"#)
    }

    @Test
    func `test encoder body with context`() throws {
        let value = ContainerValueEncoder<Int, Void>.encode { encoder, context throws(EncodingError) in
            try encoder.encode(42)
        }
        #expect(try encoded(value) == #"[42,null]"#)
    }
}
