#if SupportJSON
    import Foundation
    import Testing
    @testable import FormaCore
    @testable import FormaJSON

    private enum TestKeys: String, CodingKey {
        case first
        case second
    }

    /// Encodes `value` as the `first` member of an object.
    private func encoded<V>(_ value: ContainerValueEncoder<V, Void>) throws -> String {
        try withGenerator { generator throws(EncodingError) in
            var context: Void = ()
            try generator.container(keyedBy: TestKeys.self) { container throws(EncodingError) in
                try container.encode(with: &context, (key: .first, value: value))
            }
            return generator.string
        }
    }

    @Suite
    struct ContainerValueEncoderTests {

        @Test
        func `test array`() throws {
            let value = ContainerValueEncoder<[Int], Void>.encode([1, 2, 3])
            #expect(try encoded(value) == #"{"first":[1,2,3]}"#)
        }

        @Test
        func `test inline array`() throws {
            let inline: InlineArray<3, Int> = [1, 2, 3]
            let value = ContainerValueEncoder<InlineArray<3, Int>, Void>.encode(inline)
            #expect(try encoded(value) == #"{"first":[1,2,3]}"#)
        }

        @Test
        func `test dictionary`() throws {
            let value = ContainerValueEncoder<[String: Int], Void>.encode(["a": 1])
            #expect(try encoded(value) == #"{"first":{"a":1}}"#)
        }

        @Test
        func `test key value pairs`() throws {
            let pairs: KeyValuePairs<String, Int> = ["a": 1, "b": 2]
            let value = ContainerValueEncoder<KeyValuePairs<String, Int>, Void>.encode(pairs)
            #expect(try encoded(value) == #"{"first":{"a":1,"b":2}}"#)
        }

        @Test
        func `test keyedBy body`() throws {
            let value = ContainerValueEncoder<Void, Void>.container(keyedBy: TestKeys.self) {
                container throws(EncodingError) in
                try container.encode(
                    (
                        (key: .first, value: .encode(1)),
                        (key: .second, value: .encode(2)),
                    )
                )
            }
            #expect(try encoded(value) == #"{"first":{"first":1,"second":2}}"#)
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
            #expect(try encoded(value) == #"{"first":[1,2]}"#)
        }

        @Test
        func `test encoder body`() throws {
            let value = ContainerValueEncoder<Void, Void>.encode { encoder throws(EncodingError) in
                try encoder.encode(42)
            }
            #expect(try encoded(value) == #"{"first":42}"#)
        }

        @Test
        func `test encoder body with context`() throws {
            let value = ContainerValueEncoder<Int, Void>.encode { encoder, context throws(EncodingError) in
                try encoder.encode(42)
            }
            #expect(try encoded(value) == #"{"first":42}"#)
        }
    }
#endif
