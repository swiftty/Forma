#if SupportJSON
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
            let decoded = try decoder.container(keyedBy: CodingKeys.self) { container throws(DecodingError) in
                try container.decode(
                    to: { (value: Int, children: Deferred<[Node]>?) in (value, children) },
                    (
                        (.value, .decode(Int.self)),
                        (._children, .decode(Deferred<[Node]>?.self)),
                    ),
                )
            }
            self.value = decoded.0
            self._children = decoded.1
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
            let value = try decoder.container(keyedBy: CodingKeys.self) { container throws(DecodingError) in
                try container.decode(Deferred<Int>.self, forKey: .value)
            }
            self.value = value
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
#endif
