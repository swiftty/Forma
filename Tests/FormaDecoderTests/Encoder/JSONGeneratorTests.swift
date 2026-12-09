#if SupportJSON
    import Foundation
    import Testing
    @testable import FormaDecoder

    private struct Scalar: Encodable {
        let value: Int

        func encode(
            to encoder: inout some Encoder & ~Copyable & ~Escapable,
            with context: inout Void,
        ) throws(EncodingError) {
            try encoder.encode(value)
        }
    }

    private struct Pair: Encodable {
        let number: Int8
        let text: String

        func encode(
            to encoder: inout some Encoder & ~Copyable & ~Escapable,
            with context: inout Void,
        ) throws(EncodingError) {
            try encoder.encode(number)
            try encoder.encode(text)
        }
    }

    private final class PathRecorder {
        var paths: [CodingPath] = []
    }

    private struct PathProbe: Encodable {
        let recorder: PathRecorder

        func encode(
            to encoder: inout some Encoder & ~Copyable & ~Escapable,
            with context: inout Void,
        ) throws(EncodingError) {
            recorder.paths.append(encoder.codingPath)
            try encoder.encode(0)
        }
    }

    private enum Mode: Int8, Encodable {
        case off = 0
        case on = 1
    }

    private func encoded(_ body: (inout JSONGenerator) throws(EncodingError) -> Void) throws -> String {
        var generator = JSONGenerator(writer: JSONWriter())
        try body(&generator)
        return generator.string
    }

    @Suite
    struct JSONGeneratorTests {

        @Test
        func `test encode integers`() throws {
            #expect(try encoded { generator throws(EncodingError) in try generator.encode(0 as Int8) } == "0")
            #expect(try encoded { generator throws(EncodingError) in try generator.encode(-128 as Int8) } == "-128")
            #expect(
                try encoded { generator throws(EncodingError) in try generator.encode(Int128.min) }
                    == "-170141183460469231731687303715884105728"
            )
            #expect(
                try encoded { generator throws(EncodingError) in try generator.encode(UInt128.max) }
                    == "340282366920938463463374607431768211455"
            )
        }

        @Test
        func `test encode floating point`() throws {
            #expect(try encoded { generator throws(EncodingError) in try generator.encode(0.5 as Double) } == "0.5")
            #expect(try encoded { generator throws(EncodingError) in try generator.encode(-0.25 as Float) } == "-0.25")
            #expect(try encoded { generator throws(EncodingError) in try generator.encode(1.5 as Float16) } == "1.5")
            #expect(try encoded { generator throws(EncodingError) in try generator.encode(2.5 as CGFloat) } == "2.5")
            #expect(
                try encoded { generator throws(EncodingError) in try generator.encode(.infinity as Double) }
                    == "Infinity"
            )
        }

        @Test
        func `test encode string`() throws {
            #expect(
                try encoded { generator throws(EncodingError) in try generator.encode("a\n\"b\"") }
                    == "\"a\\n\\\"b\\\"\""
            )
        }

        @Test
        func `test encode bool`() throws {
            #expect(try encoded { generator throws(EncodingError) in try generator.encode(true) } == "true")
            #expect(try encoded { generator throws(EncodingError) in try generator.encode(false) } == "false")
        }

        @Test
        func `test encode nil`() throws {
            #expect(try encoded { generator throws(EncodingError) in try generator.encodeNil() } == "null")
        }

        @Test
        func `test encode date, uses the reference date by default`() throws {
            let date = Date(timeIntervalSinceReferenceDate: 123.5)
            #expect(try encoded { generator throws(EncodingError) in try generator.encode(date) } == "123.5")
        }

        @Test
        func `test encode data, uses base64 by default`() throws {
            #expect(
                try encoded { generator throws(EncodingError) in try generator.encode(Data([0x01, 0x02, 0x03])) }
                    == "\"AQID\""
            )
        }

        @Test
        func `test encode encodable, forwards to the value`() throws {
            var context: Void = ()
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(Scalar(value: 42), with: &context)
                } == "42"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(Pair(number: -1, text: "x"), with: &context)
                } == "-1\"x\""
            )
        }

        @Test
        func `test encode array`() throws {
            var context: Void = ()
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode([Scalar(value: 1), Scalar(value: 2)], with: &context)
                } == "[1,2]"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode([1, 2, 3] as [Int8], with: &context)
                } == "[1,2,3]"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(["a\n", "b"] as [String], with: &context)
                } == "[\"a\\n\",\"b\"]"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode([] as [Scalar], with: &context)
                } == "[]"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(
                        [[Scalar(value: 1), Scalar(value: 2)], [Scalar(value: 3)]],
                        with: &context,
                    )
                } == "[[1,2],[3]]"
            )
        }

        @Test
        func `test encode optional`() throws {
            var context: Void = ()
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(nil as Int8?, with: &context)
                } == "null"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(1 as Int8?, with: &context)
                } == "1"
            )
        }

        @Test
        func `test encode raw representable`() throws {
            var context: Void = ()
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(Mode.on, with: &context)
                } == "1"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(Mode.off, with: &context)
                } == "0"
            )
        }

        @Test
        func `test encode inline array`() throws {
            var context: Void = ()
            let value: InlineArray<3, Scalar> = [
                Scalar(value: 1), Scalar(value: 2), Scalar(value: 3),
            ]
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(value, with: &context)
                } == "[1,2,3]"
            )
        }

        @Test
        func `test encode dictionary`() throws {
            var context: Void = ()
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(["a": 1] as [String: Int8], with: &context)
                } == "{\"a\":1}"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode([:] as [String: Int8], with: &context)
                } == "{}"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode([1: "x"] as [Int: String], with: &context)
                } == "{\"1\":\"x\"}"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode([["a": 1] as [String: Int8]], with: &context)
                } == "[{\"a\":1}]"
            )
        }

        @Test
        func `test encode key value pairs`() throws {
            var context: Void = ()
            let pairs: KeyValuePairs<String, Int8> = ["b": 2, "a": 1]
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode(pairs, with: &context)
                } == "{\"b\":2,\"a\":1}"
            )
            #expect(
                try encoded { generator throws(EncodingError) in
                    try generator.encode([:] as KeyValuePairs<String, Int8>, with: &context)
                } == "{}"
            )
        }

        @Test
        func `test encode dictionary, updates the coding path`() throws {
            let recorder = PathRecorder()
            var context: Void = ()
            _ = try encoded { generator throws(EncodingError) in
                try generator.encode(["a": PathProbe(recorder: recorder)], with: &context)
            }
            #expect(recorder.paths == [CodingPath(components: [.stringKey("a")])])
        }

        @Test
        func `test encode array, updates the coding path`() throws {
            let recorder = PathRecorder()
            var context: Void = ()
            _ = try encoded { generator throws(EncodingError) in
                try generator.encode(
                    [PathProbe(recorder: recorder), PathProbe(recorder: recorder)],
                    with: &context,
                )
            }
            #expect(
                recorder.paths == [
                    CodingPath(components: [.index(0)]),
                    CodingPath(components: [.index(1)]),
                ]
            )
        }

        @Test
        func `test finish, hands the encoded bytes to Data`() throws {
            var generator = JSONGenerator(writer: JSONWriter())
            try generator.encode("a\n")
            let data = generator.finish()
            #expect(data == Data("\"a\\n\"".utf8))
        }

        @Test
        func `test codingPath, is empty by default`() {
            let generator = JSONGenerator(writer: JSONWriter())
            #expect(generator.codingPath.components.isEmpty)
        }
    }
#endif
