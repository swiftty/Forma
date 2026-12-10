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

    @Suite
    struct JSONEncoderTests {

        @Test
        func `test encode, writes a primitive`() throws {
            let encoder = FormaDecoder::JSONEncoder()
            let data = try encoder.encode("a\n")
            #expect(data == Data("\"a\\n\"".utf8))
        }

        @Test
        func `test encode, writes an array`() throws {
            let encoder = FormaDecoder::JSONEncoder()
            let data = try encoder.encode([1, 2, 3] as [Int8])
            #expect(data == Data("[1,2,3]".utf8))
        }

        @Test
        func `test encode, writes an encodable value`() throws {
            let encoder = FormaDecoder::JSONEncoder()
            let data = try encoder.encode(Scalar(value: 42))
            #expect(data == Data("42".utf8))
        }

        @Test
        func `test encode, forwards the context`() throws {
            let encoder = FormaDecoder::JSONEncoder()
            var context: Void = ()
            let data = try encoder.encode(Optional<Int8>.some(1), with: &context)
            #expect(data == Data("1".utf8))
        }

        @Test
        func `test encode, empty output is empty Data`() throws {
            let encoder = FormaDecoder::JSONEncoder()
            let data = try encoder.encode([Int8]())
            #expect(data == Data("[]".utf8))
        }
    }
#endif
