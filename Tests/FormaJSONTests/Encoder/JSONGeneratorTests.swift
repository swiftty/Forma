import Foundation
import Testing
@testable import FormaCore
@testable import FormaJSON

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

private struct ContainerValue: Encodable {
    let value: Int8

    func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        var container = try encoder.container()
        try container.encode(value)
        try container.encode(value)
        try container.finish()
    }
}

private final class PathRecorder {
    var paths: [CodingPath] = []
}

private final class KeyConversionRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var _seen: [String] = []

    var seen: [String] {
        lock.lock()
        defer { lock.unlock() }
        return _seen
    }

    var count: Int { seen.count }

    func record(_ value: String) {
        lock.lock()
        defer { lock.unlock() }
        _seen.append(value)
    }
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

private enum TestKeys: String, CodingKey {
    case first
    case second
}

private enum SnakeKeys: String, CodingKey {
    case oneTwo
    case threeFour
}

private func encoded(
    options: FormaJSON.JSONEncoder.Options = .init(),
    _ body: (inout JSONGenerator) throws(EncodingError) -> Void,
) throws -> String {
    try withGenerator(options: options) { generator in
        try body(&generator)
        return generator.string
    }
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
    func `test encode date, uses the configured strategy`() throws {
        let date = Date(timeIntervalSince1970: 1.5)

        #expect(
            try encoded(options: .init(dateEncodingStrategy: .deferredToDate)) {
                generator throws(EncodingError) in
                try generator.encode(date)
            } == "-978307198.5"
        )
        #expect(
            try encoded(options: .init(dateEncodingStrategy: .secondsSince1970)) {
                generator throws(EncodingError) in
                try generator.encode(date)
            } == "1.5"
        )
        #expect(
            try encoded(options: .init(dateEncodingStrategy: .millisecondsSince1970)) {
                generator throws(EncodingError) in
                try generator.encode(date)
            } == "1500.0"
        )
    }

    @Test
    func `test encode date, writes iso8601`() throws {
        let date = Date(timeIntervalSinceReferenceDate: 123.5)
        #expect(
            try encoded(options: .init(dateEncodingStrategy: .iso8601)) {
                generator throws(EncodingError) in
                try generator.encode(date)
            } == "\"2001-01-01T00:02:03.500Z\""
        )
    }

    @Test
    func `test encode date, writes with the formatter`() throws {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.locale = Locale(identifier: "en_US_POSIX")

        let date = Date(timeIntervalSinceReferenceDate: 123.5)
        #expect(
            try encoded(options: .init(dateEncodingStrategy: .formatted(formatter))) {
                generator throws(EncodingError) in
                try generator.encode(date)
            } == "\"2001-01-01 00:02:03\""
        )
    }

    @Test
    func `test encode date, calls the custom encoder`() throws {
        let options = FormaJSON.JSONEncoder.Options(
            dateEncodingStrategy: .custom { date, encoder throws(EncodingError) in
                try encoder.encode(Int(date.timeIntervalSince1970))
            }
        )
        #expect(
            try encoded(options: options) { generator throws(EncodingError) in
                try generator.encode(Date(timeIntervalSince1970: 42))
            } == "42"
        )
    }

    @Test
    func `test encode data, uses base64 by default`() throws {
        #expect(
            try encoded { generator throws(EncodingError) in try generator.encode(Data([0x01, 0x02, 0x03])) }
                == "\"AQID\""
        )
    }

    @Test
    func `test encode data, uses the configured strategy`() throws {
        let data = Data([1, 2, 3])

        #expect(
            try encoded(options: .init(dataEncodingStrategy: .deferredToData)) {
                generator throws(EncodingError) in
                try generator.encode(data)
            } == "[1,2,3]"
        )
        #expect(
            try encoded(options: .init(dataEncodingStrategy: .base64)) {
                generator throws(EncodingError) in
                try generator.encode(data)
            } == "\"AQID\""
        )
        #expect(
            try encoded(
                options: .init(
                    dataEncodingStrategy: .custom { data, encoder throws(EncodingError) in
                        try encoder.encode(data.count)
                    }
                )
            ) { generator throws(EncodingError) in
                try generator.encode(data)
            } == "3"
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
    func `test container, writes elements in order`() throws {
        #expect(
            try encoded { generator throws(EncodingError) in
                var container = try generator.container()
                try container.encode(1 as Int8)
                try container.encode("a\n")
                try container.encode(true)
                try container.finish()
            } == "[1,\"a\\n\",true]"
        )
    }

    @Test
    func `test container, writes null with encodeNil()`() throws {
        #expect(
            try encoded { generator throws(EncodingError) in
                var container = try generator.container()
                try container.encode(1 as Int8)
                try container.encodeNil()
                try container.encode(3 as Int8)
                try container.finish()
            } == "[1,null,3]"
        )
    }

    @Test
    func `test container, writes an empty array`() throws {
        #expect(
            try encoded { generator throws(EncodingError) in
                let container = try generator.container()
                try container.finish()
            } == "[]"
        )
    }

    @Test
    func `test container, nests unkeyed containers`() throws {
        #expect(
            try encoded { generator throws(EncodingError) in
                var container = try generator.container()
                try container.encode(ContainerValue(value: 1))
                try container.encode(ContainerValue(value: 2))
                try container.finish()
            } == "[[1,1],[2,2]]"
        )
    }

    @Test
    func `test container keyedBy, updates the coding path`() throws {
        let recorder = PathRecorder()
        _ = try encoded { generator throws(EncodingError) in
            var container = try generator.container()
            try container.encode(PathProbe(recorder: recorder))
            try container.encode(PathProbe(recorder: recorder))
            try container.finish()
        }
        #expect(
            recorder.paths == [
                CodingPath(components: [.index(0)]),
                CodingPath(components: [.index(1)]),
            ]
        )
    }

    @Test
    func `test container keyedBy, writes an object`() throws {
        #expect(
            try encoded { generator throws(EncodingError) in
                var container = try generator.container(keyedBy: TestKeys.self)
                try container.encode(1 as Int8, forKey: .first)
                try container.encode("a\n", forKey: .second)
                try container.finish()
            } == "{\"first\":1,\"second\":\"a\\n\"}"
        )
    }

    @Test
    func `test container keyedBy, writes an empty object`() throws {
        #expect(
            try encoded { generator throws(EncodingError) in
                let container = try generator.container(keyedBy: TestKeys.self)
                try container.finish()
            } == "{}"
        )
    }

    @Test
    func `test container, updates the coding path`() throws {
        let recorder = PathRecorder()
        _ = try encoded { generator throws(EncodingError) in
            var container = try generator.container(keyedBy: TestKeys.self)
            try container.encode(PathProbe(recorder: recorder), forKey: .first)
            try container.encode(PathProbe(recorder: recorder), forKey: .second)
            try container.finish()
        }
        #expect(
            recorder.paths == [
                CodingPath(components: [.stringKey("first")]),
                CodingPath(components: [.stringKey("second")]),
            ]
        )
    }

    @Test
    func `test pretty printed array`() throws {
        var context: Void = ()
        #expect(
            try encoded(options: .init(outputFormatting: .prettyPrinted)) { generator throws(EncodingError) in
                try generator.encode([[Scalar(value: 1)], [Scalar(value: 2)]], with: &context)
            } == "[\n  [\n    1\n  ],\n  [\n    2\n  ]\n]"
        )
    }

    @Test
    func `test pretty printed empty containers`() throws {
        var context: Void = ()
        #expect(
            try encoded(options: .init(outputFormatting: .prettyPrinted)) { generator throws(EncodingError) in
                try generator.encode([] as [Scalar], with: &context)
            } == "[]"
        )
        #expect(
            try encoded(options: .init(outputFormatting: .prettyPrinted)) { generator throws(EncodingError) in
                try generator.encode([:] as [String: Int8], with: &context)
            } == "{}"
        )
    }

    @Test
    func `test pretty printed object, sorts keys`() throws {
        var context: Void = ()
        #expect(
            try encoded(options: .init(outputFormatting: [.prettyPrinted, .sortedKeys])) {
                generator throws(EncodingError) in
                try generator.encode(["b": 1, "a": 2] as [String: Int8], with: &context)
            } == "{\n  \"a\": 2,\n  \"b\": 1\n}"
        )
    }

    @Test
    func `test sorted keys, sorts dictionary keys`() throws {
        var context: Void = ()
        #expect(
            try encoded(options: .init(outputFormatting: .sortedKeys)) { generator throws(EncodingError) in
                try generator.encode(["b": 1, "a": 2] as [String: Int8], with: &context)
            } == "{\"a\":2,\"b\":1}"
        )
    }

    @Test
    func `test container, sorts keys when sortedKeys is set`() throws {
        #expect(
            try encoded(options: .init(outputFormatting: .sortedKeys)) { generator throws(EncodingError) in
                var container = try generator.container(keyedBy: TestKeys.self)
                try container.encode(2 as Int8, forKey: .second)
                try container.encode(1 as Int8, forKey: .first)
                try container.finish()
            } == "{\"first\":1,\"second\":2}"
        )
    }

    @Test
    func `test container, converts keys to snake case`() throws {
        #expect(
            try encoded(options: .init(keyEncodingStrategy: .convertToSnakeCase)) {
                generator throws(EncodingError) in
                var container = try generator.container(keyedBy: SnakeKeys.self)
                try container.encode(1 as Int8, forKey: .oneTwo)
                try container.encode(2 as Int8, forKey: .threeFour)
                try container.finish()
            } == "{\"one_two\":1,\"three_four\":2}"
        )
    }

    @Test
    func `test container, applies the custom key strategy`() throws {
        let options = FormaJSON.JSONEncoder.Options(
            keyEncodingStrategy: .custom { path in
                switch path.components.last {
                case .stringKey(let value): return AnyCodingKey(stringValue: "custom_\(value)")
                case .intKey(let value): return AnyCodingKey(intValue: value)
                case .index(let index): return AnyCodingKey(intValue: index)
                case .none: return AnyCodingKey(stringValue: "custom")
                }
            }
        )
        #expect(
            try encoded(options: options) { generator throws(EncodingError) in
                var container = try generator.container(keyedBy: TestKeys.self)
                try container.encode(1 as Int8, forKey: .first)
                try container.encode(2 as Int8, forKey: .second)
                try container.finish()
            } == "{\"custom_first\":1,\"custom_second\":2}"
        )
    }

    @Test
    func `test encode dictionary, converts keys to snake case`() throws {
        var context: Void = ()
        #expect(
            try encoded(options: .init(keyEncodingStrategy: .convertToSnakeCase)) {
                generator throws(EncodingError) in
                try generator.encode(["oneTwo": 1] as [String: Int8], with: &context)
            } == "{\"one_two\":1}"
        )
    }

    @Test
    func `test sorted keys, sorts dictionary keys by snake case`() throws {
        var context: Void = ()
        #expect(
            try encoded(
                options: .init(outputFormatting: .sortedKeys, keyEncodingStrategy: .convertToSnakeCase)
            ) { generator throws(EncodingError) in
                try generator.encode(["threeFour": 2, "oneTwo": 1] as [String: Int8], with: &context)
            } == "{\"one_two\":1,\"three_four\":2}"
        )
    }

    @Test
    func `test sorted keys, sorts String dictionary keys lexicographically`() throws {
        var context: Void = ()
        #expect(
            try encoded(options: .init(outputFormatting: .sortedKeys)) { generator throws(EncodingError) in
                try generator.encode(["2": 2, "10": 1] as [String: Int8], with: &context)
            } == "{\"10\":1,\"2\":2}"
        )
    }

    @Test
    func `test sorted keys, converts each dictionary key once and sorts by converted key`() throws {
        let recorder = KeyConversionRecorder()
        let options = FormaJSON.JSONEncoder.Options(
            outputFormatting: .sortedKeys,
            keyEncodingStrategy: .custom { path in
                switch path.components.last {
                case .stringKey(let value):
                    recorder.record(value)
                    return AnyCodingKey(stringValue: String(value.reversed()))
                case .intKey(let value): return AnyCodingKey(intValue: value)
                case .index(let index): return AnyCodingKey(intValue: index)
                case .none: return AnyCodingKey(stringValue: "custom")
                }
            },
        )
        var context: Void = ()
        // "ab" converts to "ba" and "ba" to "ab", so the converted order
        // reverses the raw order.
        #expect(
            try encoded(options: options) { generator throws(EncodingError) in
                try generator.encode(["ab": 1, "ba": 2] as [String: Int8], with: &context)
            } == "{\"ab\":2,\"ba\":1}"
        )
        #expect(recorder.count == 2)
        #expect(Set(recorder.seen) == ["ab", "ba"])
    }

    @Test
    func `test sorted keys, converts each keyValuePairs key once and sorts by converted key`() throws {
        let recorder = KeyConversionRecorder()
        let options = FormaJSON.JSONEncoder.Options(
            outputFormatting: .sortedKeys,
            keyEncodingStrategy: .custom { path in
                switch path.components.last {
                case .stringKey(let value):
                    recorder.record(value)
                    return AnyCodingKey(stringValue: String(value.reversed()))
                case .intKey(let value): return AnyCodingKey(intValue: value)
                case .index(let index): return AnyCodingKey(intValue: index)
                case .none: return AnyCodingKey(stringValue: "custom")
                }
            },
        )
        var context: Void = ()
        #expect(
            try encoded(options: options) { generator throws(EncodingError) in
                let pairs: KeyValuePairs<String, Int8> = ["ba": 2, "ab": 1]
                try generator.encode(pairs, with: &context)
            } == "{\"ab\":2,\"ba\":1}"
        )
        #expect(recorder.count == 2)
    }

    @Test
    func `test sorted keys, converts each container key once and sorts by converted key`() throws {
        let recorder = KeyConversionRecorder()
        let options = FormaJSON.JSONEncoder.Options(
            outputFormatting: .sortedKeys,
            keyEncodingStrategy: .custom { path in
                switch path.components.last {
                case .stringKey(let value):
                    recorder.record(value)
                    return AnyCodingKey(stringValue: String(value.reversed()))
                case .intKey(let value): return AnyCodingKey(intValue: value)
                case .index(let index): return AnyCodingKey(intValue: index)
                case .none: return AnyCodingKey(stringValue: "custom")
                }
            },
        )
        #expect(
            try encoded(options: options) { generator throws(EncodingError) in
                var container = try generator.container(keyedBy: TestKeys.self)
                try container.encode(1 as Int8, forKey: .first)
                try container.encode(2 as Int8, forKey: .second)
                try container.finish()
            } == "{\"dnoces\":2,\"tsrif\":1}"
        )
        #expect(recorder.count == 2)
        #expect(Set(recorder.seen) == ["first", "second"])
    }

    @Test
    func `test codingPath, is empty by default`() {
        withGenerator { generator in
            #expect(generator.codingPath.components.isEmpty)
        }
    }
}
