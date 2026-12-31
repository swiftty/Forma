#if Macros
    import Foundation
    import Testing
    @testable public import Forma
    import FormaJSON

    @Encodable
    private struct MacroEncodableRecord {
        var id: Int
        let name: String
        var score: Double
        var tags: [String]
    }

    @Encodable
    public struct MacroPublicEncodableRecord {
        public let value: Int

        public init(value: Int) {
            self.value = value
        }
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
    private enum MacroEncodableEnumRecord: String {
        case swift
        case forma
    }

    @Encodable
    private struct MacroEncodableRawRepresentableRecord: RawRepresentable {
        var rawValue: Int

        init?(rawValue: Int) {
            self.rawValue = rawValue
        }
    }

    @Encodable
    struct MacroEncodableParent {
        var child: Child

        func encode(to encoder: inout some Encoder & ~Copyable & ~Escapable, with context: inout ())
            throws(EncodingError)
        {
            try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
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

    @Codable
    public struct MacroPublicCodableRecord: Equatable {
        public let id: Int
        public let name: String

        public init(id: Int, name: String) {
            self.id = id
            self.name = name
        }
    }

    @Codable
    private struct MacroCodableMacroRecord: Equatable {
        var id: Int
        let name: String
        var tags: [String]
        var note: String?
    }

    @Codable
    private struct MacroCodableMacroEmptyRecord: Equatable {
    }

    @Codable
    private enum MacroCodableMacroEnumRecord: String, Equatable {
        case swift
        case forma
    }

    @Codable
    private struct MacroCodableRawRepresentableRecord: RawRepresentable, Equatable {
        var rawValue: String

        init?(rawValue: String) {
            self.rawValue = rawValue
        }
    }

    @Codable(keyStrategy: .snakecased)
    private struct MacroCodableMacroSnakeCaseRecord: Equatable {
        var userName: String
        var createdAt: Int
    }

    @Codable
    private struct MacroCodableMacroCustomKeyRecord: Equatable {
        var value: Int

        private enum CodingKeys: String, CodingKey {
            case value = "v"
        }
    }

    @Codable
    struct MacroCodableMacroParent {
        var child: Child
    }

    extension MacroCodableMacroParent {
        @Codable
        struct Child {
            var value: Int
            var other: Other
        }

        @Codable
        struct Other {
            var value: Float
        }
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
    private func `encodable macro encodes public structures`() throws {
        #expect(try encodedJSON(MacroPublicEncodableRecord(value: 7)) == #"{"value":7}"#)
    }

    @Test
    private func `codable macro round trips public structures`() throws {
        let value = MacroPublicCodableRecord(id: 1, name: "swift")
        let data = try JSONEncoder().encode(value)
        #expect(try JSONDecoder().decode(MacroPublicCodableRecord.self, from: data) == value)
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
    private func `encodable macro encodes raw representable enums`() throws {
        #expect(try encodedJSON(MacroEncodableEnumRecord.forma) == #""forma""#)
    }

    @Test
    private func `codable macro round trips raw representable enums`() throws {
        let value = MacroCodableMacroEnumRecord.forma
        let data = try JSONEncoder().encode(value)
        #expect(String(decoding: data, as: UTF8.self) == #""forma""#)
        #expect(try JSONDecoder().decode(MacroCodableMacroEnumRecord.self, from: data) == value)
    }

    @Test
    private func `encodable macro encodes raw representable structures by raw value`() throws {
        let value = try #require(MacroEncodableRawRepresentableRecord(rawValue: 3))
        #expect(try encodedJSON(value) == #"3"#)
    }

    @Test
    private func `codable macro round trips raw representable structures`() throws {
        let value = try #require(MacroCodableRawRepresentableRecord(rawValue: "swift"))
        let data = try JSONEncoder().encode(value)
        #expect(String(decoding: data, as: UTF8.self) == #""swift""#)
        #expect(try JSONDecoder().decode(MacroCodableRawRepresentableRecord.self, from: data) == value)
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
    private func `codable macro round trips`() throws {
        let value = MacroCodableMacroRecord(id: 1, name: "swift", tags: ["a", "b"], note: nil)
        let data = try JSONEncoder().encode(value)
        #expect(try JSONDecoder().decode(MacroCodableMacroRecord.self, from: data) == value)

        let annotated = MacroCodableMacroRecord(id: 2, name: "swift", tags: [], note: "note")
        let annotatedData = try JSONEncoder().encode(annotated)
        #expect(try JSONDecoder().decode(MacroCodableMacroRecord.self, from: annotatedData) == annotated)
    }

    @Test
    private func `codable macro round trips an empty structure`() throws {
        let data = try JSONEncoder().encode(MacroCodableMacroEmptyRecord())
        #expect(
            try JSONDecoder().decode(MacroCodableMacroEmptyRecord.self, from: data) == MacroCodableMacroEmptyRecord())
    }

    @Test
    private func `codable macro converts keys to snake case`() throws {
        let value = MacroCodableMacroSnakeCaseRecord(userName: "swift", createdAt: 1)
        let data = try JSONEncoder().encode(value)
        #expect(String(decoding: data, as: UTF8.self) == #"{"user_name":"swift","created_at":1}"#)
        #expect(try JSONDecoder().decode(MacroCodableMacroSnakeCaseRecord.self, from: data) == value)
    }

    @Test
    private func `codable macro uses an existing CodingKeys enum`() throws {
        let value = MacroCodableMacroCustomKeyRecord(value: 7)
        let data = try JSONEncoder().encode(value)
        #expect(String(decoding: data, as: UTF8.self) == #"{"v":7}"#)
        #expect(try JSONDecoder().decode(MacroCodableMacroCustomKeyRecord.self, from: data) == value)
    }

    @Test
    private func `codable macro round trips nested structures`() throws {
        let value = MacroCodableMacroParent(child: .init(value: 1, other: .init(value: 2.5)))
        let data = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode(MacroCodableMacroParent.self, from: data)
        #expect(decoded.child.value == 1)
        #expect(decoded.child.other.value == 2.5)
    }
#endif
