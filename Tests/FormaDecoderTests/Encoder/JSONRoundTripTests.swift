#if SupportJSON
    import Foundation
    import Testing
    @testable import FormaDecoder

    private struct RoundTripRecord: FormaDecoder::Encodable, FormaDecoder::Decodable, Equatable {
        let id: Int
        let name: String
        let isActive: Bool
        let score: Double

        private enum CodingKeys: String, CodingKey {
            case id
            case name
            case isActive
            case score
        }

        init(id: Int, name: String, isActive: Bool, score: Double) {
            self.id = id
            self.name = name
            self.isActive = isActive
            self.score = score
        }

        init(
            from decoder: inout some FormaDecoder::Decoder & ~Escapable,
            context: inout Void,
        ) throws(FormaDecoder::DecodingError) {
            self = try decoder.container(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in
                try container.decode(
                    to: {
                        (id: Int, name: String, isActive: Bool, score: Double) in
                        RoundTripRecord(id: id, name: name, isActive: isActive, score: score)
                    },
                    (
                        (.id, .decode(Int.self)),
                        (.name, .decode(String.self)),
                        (.isActive, .decode(Bool.self)),
                        (.score, .decode(Double.self)),
                    ),
                )
            }
        }

        func encode(
            to encoder: inout some FormaDecoder::Encoder & ~Copyable & ~Escapable,
            with context: inout Void,
        ) throws(FormaDecoder::EncodingError) {
            try encoder.container(keyedBy: CodingKeys.self) { container throws(FormaDecoder::EncodingError) in
                try container.encode(
                    (
                        (key: .id, value: .encode(id)),
                        (key: .name, value: .encode(name)),
                        (key: .isActive, value: .encode(isActive)),
                        (key: .score, value: .encode(score)),
                    )
                )
            }
        }
    }

    /// Encodes `value` with `JSONEncoder` and decodes it back with `JSONDecoder`.
    private func roundTrip<T>(
        _ value: T,
        encodeOptions: FormaDecoder::JSONEncoder.Options = .init(),
        decodeOptions: FormaDecoder::JSONDecoder.Options = .init(),
    ) throws -> T
    where
        T: FormaDecoder::Encodable & FormaDecoder::Decodable & Equatable,
        T.EncodingContext == Void,
        T.DecodingContext == Void
    {
        let data = try FormaDecoder::JSONEncoder(options: encodeOptions).encode(value)
        return try FormaDecoder::JSONDecoder(options: decodeOptions).decode(T.self, from: data)
    }

    @Suite
    struct JSONRoundTripTests {

        @Test
        func `test round trip, primitives`() throws {
            #expect(try roundTrip("a\nb\"c\\d") == "a\nb\"c\\d")
            #expect(try roundTrip(Int8.min) == Int8.min)
            #expect(try roundTrip([1, 2, 3] as [Int8]) == [1, 2, 3])
            #expect(try roundTrip(["b": 2, "a": 1] as [String: Int8]) == ["b": 2, "a": 1])
            #expect(try roundTrip(nil as Int8?) == nil)
            #expect(try roundTrip(1 as Int8?) == 1)
        }

        @Test
        func `test round trip, record`() throws {
            let record = RoundTripRecord(id: 1, name: "user", isActive: true, score: 1.5)
            #expect(try roundTrip(record) == record)

            let records = [
                record,
                RoundTripRecord(id: 2, name: "", isActive: false, score: -0.5),
            ]
            #expect(try roundTrip(records) == records)
        }

        @Test
        func `test round trip, pretty printed`() throws {
            let record = RoundTripRecord(id: 1, name: "user", isActive: true, score: 1.5)
            #expect(try roundTrip(record, encodeOptions: .init(outputFormatting: .prettyPrinted)) == record)
        }

        @Test
        func `test round trip, key encoding strategy`() throws {
            let record = RoundTripRecord(id: 1, name: "user", isActive: true, score: 1.5)
            #expect(
                try roundTrip(
                    record,
                    encodeOptions: .init(keyEncodingStrategy: .convertToSnakeCase),
                    decodeOptions: .init(keyDecodingStrategy: .convertFromSnakeCase),
                ) == record
            )
        }

        @Test
        func `test round trip, date strategies`() throws {
            let date = Date(timeIntervalSinceReferenceDate: 123.5)

            #expect(try roundTrip(date) == date)
            #expect(
                try roundTrip(
                    date,
                    encodeOptions: .init(dateEncodingStrategy: .secondsSince1970),
                    decodeOptions: .init(dateDecodingStrategy: .secondsSince1970),
                ) == date
            )
            #expect(
                try roundTrip(
                    date,
                    encodeOptions: .init(dateEncodingStrategy: .millisecondsSince1970),
                    decodeOptions: .init(dateDecodingStrategy: .millisecondsSince1970),
                ) == date
            )
            #expect(
                try roundTrip(
                    date,
                    encodeOptions: .init(dateEncodingStrategy: .iso8601),
                    decodeOptions: .init(dateDecodingStrategy: .iso8601),
                ) == date
            )
        }

        @Test
        func `test round trip, formatted date`() throws {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.locale = Locale(identifier: "en_US_POSIX")

            let date = Date(timeIntervalSinceReferenceDate: 123)
            let decoded = try roundTrip(
                date,
                encodeOptions: .init(dateEncodingStrategy: .formatted(formatter)),
                decodeOptions: .init(dateDecodingStrategy: .formatted(formatter)),
            )
            #expect(abs(decoded.timeIntervalSince(date)) < 1)
        }

        @Test
        func `test round trip, data strategies`() throws {
            let data = Data([0, 1, 2, 127, 255])

            #expect(try roundTrip(data) == data)
            #expect(
                try roundTrip(
                    data,
                    encodeOptions: .init(dataEncodingStrategy: .deferredToData),
                    decodeOptions: .init(dataDecodingStrategy: .deferredToData),
                ) == data
            )
        }
    }
#endif
