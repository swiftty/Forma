#if SupportJSON
    import Foundation
    import Testing
    @testable import FormaDecoder

    private struct Scalar: Encodable {
        let value: Int

        func encode(to encoder: inout some Encoder & ~Copyable & ~Escapable) throws(EncodingError) {
            try encoder.encode(value)
        }
    }

    private struct Pair: Encodable {
        let number: Int8
        let text: String

        func encode(to encoder: inout some Encoder & ~Copyable & ~Escapable) throws(EncodingError) {
            try encoder.encode(number)
            try encoder.encode(text)
        }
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
            #expect(try encoded { generator throws(EncodingError) in try generator.encode(Scalar(value: 42)) } == "42")
            #expect(
                try encoded { generator throws(EncodingError) in try generator.encode(Pair(number: -1, text: "x")) }
                    == "-1\"x\""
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
