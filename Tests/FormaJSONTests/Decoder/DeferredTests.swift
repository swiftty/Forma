import Foundation
import Testing
@testable import FormaCore
@testable import FormaJSON

/// A recursive type whose children are decoded through `Deferred`.
private struct Node: Decodable {
    var value: Int

    private var _children: Deferred<[Node]>?
    var children: [Node] { _children?.value ?? [] }

    private enum CodingKeys: String, CodingKey {
        case value
        case _children = "children"
    }

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout Void,
    ) throws(DecodingError) {
        var container = try decoder.container(keyedBy: CodingKeys.self)

        var value: Int?
        var children: Deferred<[Node]>??
        while let field = try container.nextField() {
            switch field.key {
            case .value:
                value = try container.decodeField(field, as: Int.self)
            case ._children:
                children = try container.decodeField(field, as: Deferred<[Node]>?.self)
            case nil:
                try container.skipField(field)
            }
        }

        self.value = try value.orDataCorrupted()
        self._children = children ?? nil
    }
}

@Test
private func `deferred value resolves after decoding`() throws {
    let values = try FormaJSON.JSONDecoder().decode(Deferred<[Int]>.self, from: Data("[1, 2, 3]".utf8))
    #expect(values.value == [1, 2, 3])
}

/// A plain stored property of the deferred type, without property wrapper
/// syntax.
private struct DeferredHolder: Decodable {
    var value: Deferred<Int>

    private enum CodingKeys: String, CodingKey {
        case value
    }

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout Void,
    ) throws(DecodingError) {
        var container = try decoder.container(keyedBy: CodingKeys.self)

        var value: Deferred<Int>?
        while let field = try container.nextField() {
            switch field.key {
            case .value:
                value = try container.decodeField(field, as: Deferred<Int>.self)
            case nil:
                try container.skipField(field)
            }
        }

        self.value = try value.orDataCorrupted()
    }
}

@Test
private func `deferred non-optional value resolves`() throws {
    let value = try FormaJSON.JSONDecoder().decode(Deferred<Int>.self, from: Data("42".utf8))
    #expect(value.value == 42)
}

@Test
private func `deferred stored property without a property wrapper decodes`() throws {
    let holder = try FormaJSON.JSONDecoder().decode(
        DeferredHolder.self,
        from: Data(#"{"value": 7}"#.utf8),
    )
    #expect(holder.value.value == 7)
}

@Test
private func `deeply nested recursive values decode without recursion`() throws {
    let depth = 300

    // {"value": 0, "children": [{"value": 1, "children": [...]}]}
    var json = ""
    json.reserveCapacity(depth * 40)
    for index in 0..<depth {
        json += "{\"value\":\(index),\"children\":["
    }
    json += "{\"value\":\(depth),\"children\":[]}"
    for _ in 0..<depth {
        json += "]}"
    }

    let root = try FormaJSON.JSONDecoder().decode(Node.self, from: Data(json.utf8))

    // Walk the tree with an explicit stack: the decoded tree is as deep as
    // the input, so a recursive walk would defeat the purpose of the test.
    var stack = [root]
    var values: [Int] = []
    while let node = stack.popLast() {
        values.append(node.value)
        stack.append(contentsOf: node.children)
    }
    #expect(values.count == depth + 1)
    #expect(values.max() == depth)
}

@Test
private func `deferred decoding errors are reported`() {
    #expect(throws: FormaCore.DecodingError.self) {
        try FormaJSON.JSONDecoder().decode(Deferred<[Int]>.self, from: Data("{\"a\": 1}".utf8))
    }
}
