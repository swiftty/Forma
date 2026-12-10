#if SupportJSON
    import Foundation
    import Testing
    @testable public import FormaDecoderMacros

    @Encodable
    private struct MacroEncodableRecord {
        var id: Int
        let name: String
        var score: Double
        var tags: [String]
    }

    @Encodable
    private struct MacroEncodableEmptyRecord {
    }

    @Encodable
    private struct MacroEncodableMixedRecord {
        var value: Int
        var observed: Int = 0 {
            didSet {}
        }

        var doubled: Int {
            value * 2
        }

        static let ignored = 0
    }

    @Encodable
    private struct MacroEncodableInferredRecord {
        var value = 10
        var name = "default"
        var enabled = true
    }

    @Encodable
    private struct MacroEncodableOptionalRecord {
        var value: Int?
        var name: String?
    }

    @Encodable
    private struct MacroEncodableCustomKeyRecord {
        var value: Int

        private enum CodingKeys: String, CodingKey {
            case value = "v"
        }
    }

    @Encodable
struct MacroEncodableParent {
        var child: Child

        func encode(to encoder: inout some Encoder & ~Copyable & ~Escapable, with context: inout ()) throws(EncodingError) {
                _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(FormaDecoder::EncodingError) in
                    try container.encode(
                        with: &context,
                        ((.child, .encode(self.child))),
                    )
                }
        }
    }

    extension MacroEncodableParent {
        @Encodable
        struct Child {
            var value: Int
            var other: Other
        }

        @Encodable
        struct Other {
            var value: Float
        }
    }

    private struct MacroEncodingContext: ~Copyable {
        var factor: Int
    }

    private struct MacroContextualEncodableValue: Encodable {
        typealias EncodingContext = MacroEncodingContext

        let value: Int

        func encode(
            to encoder: inout some Encoder & ~Copyable & ~Escapable,
            with context: inout MacroEncodingContext,
        ) throws(EncodingError) {
            try encoder.encode(value * context.factor)
        }
    }

    @Encodable
    private struct MacroContextualEncodableRecord {
        typealias EncodingContext = MacroEncodingContext

        let value: MacroContextualEncodableValue
        let count: Int
    }

    @Decodable
    @Encodable
    private struct MacroCodableRecord: Equatable {
        var id: Int
        let name: String
        var tags: [String]
        var note: String?

        private enum CodingKeys: String, CodingKey {
            case id
            case name
            case tags
            case note = "extra"
        }
    }

    @Decodable
    @Encodable
    private struct MacroCodableGeneratedKeysRecord: Equatable {
        var id: Int
        let name: String
        var tags: [String]
    }

    @Decodable
    @Encodable
    private struct MacroCodableEmptyRecord: Equatable {
    }

    private func encodedJSON<T: Encodable>(_ value: T) throws -> String
    where T.EncodingContext == Void {
        let data = try JSONEncoder().encode(value)
        return String(decoding: data, as: UTF8.self)
    }

    @Test
    private func `encodable macro encodes stored properties`() throws {
        let value = MacroEncodableRecord(id: 1, name: "swift", score: 2.5, tags: ["a", "b"])
        #expect(try encodedJSON(value) == #"{"id":1,"name":"swift","score":2.5,"tags":["a","b"]}"#)
    }

    @Test
    private func `encodable macro encodes an empty object`() throws {
        #expect(try encodedJSON(MacroEncodableEmptyRecord()) == "{}")
    }

    @Test
    private func `encodable macro ignores computed and static properties`() throws {
        let value = MacroEncodableMixedRecord(value: 3, observed: 4)
        #expect(try encodedJSON(value) == #"{"value":3,"observed":4}"#)
    }

    @Test
    private func `encodable macro encodes properties with inferred types`() throws {
        #expect(try encodedJSON(MacroEncodableInferredRecord()) == #"{"value":10,"name":"default","enabled":true}"#)
    }

    @Test
    private func `encodable macro encodes missing optionals as null`() throws {
        let value = MacroEncodableOptionalRecord(value: nil, name: "swift")
        #expect(try encodedJSON(value) == #"{"value":null,"name":"swift"}"#)
    }

    @Test
    private func `encodable macro uses an existing CodingKeys enum`() throws {
        #expect(try encodedJSON(MacroEncodableCustomKeyRecord(value: 7)) == #"{"v":7}"#)
    }

    @Test
    private func `encodable macro encodes nested structures`() throws {
        let value = MacroEncodableParent(
            child: .init(value: 1, other: .init(value: 2.5))
        )
        #expect(try encodedJSON(value) == #"{"child":{"value":1,"other":{"value":2.5}}}"#)
    }

    @Test
    private func `encodable macro passes the encoding context to properties`() throws {
        var context = MacroEncodingContext(factor: 4)

        let data = try JSONEncoder().encode(
            MacroContextualEncodableRecord(value: MacroContextualEncodableValue(value: 3), count: 5),
            with: &context,
        )

        #expect(String(decoding: data, as: UTF8.self) == #"{"value":12,"count":5}"#)
    }

    @Test
    private func `codable macros round trip`() throws {
        let value = MacroCodableRecord(id: 1, name: "swift", tags: ["a"], note: nil)
        let data = try JSONEncoder().encode(value)
        #expect(try JSONDecoder().decode(MacroCodableRecord.self, from: data) == value)

        let annotated = MacroCodableRecord(id: 2, name: "swift", tags: [], note: "note")
        let annotatedData = try JSONEncoder().encode(annotated)
        #expect(try JSONDecoder().decode(MacroCodableRecord.self, from: annotatedData) == annotated)
    }

    @Test
    private func `codable macros share generated CodingKeys`() throws {
        let value = MacroCodableGeneratedKeysRecord(id: 1, name: "swift", tags: ["a", "b"])
        let data = try JSONEncoder().encode(value)
        #expect(try JSONDecoder().decode(MacroCodableGeneratedKeysRecord.self, from: data) == value)
    }

    @Test
    private func `codable macros round trip an empty structure`() throws {
        let data = try JSONEncoder().encode(MacroCodableEmptyRecord())
        #expect(try JSONDecoder().decode(MacroCodableEmptyRecord.self, from: data) == MacroCodableEmptyRecord())
    }
#endif
