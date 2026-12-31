#if SupportJSON
    import struct Foundation.Data
    import Testing
    @testable import FormaCore
    @testable import FormaJSON

    private enum DataKey: String, CodingKey {
        case payload
        case value
    }

    private struct DataAndValue: Decodable, Equatable {
        var payload: Data
        var value: Int

        init(payload: Data, value: Int) {
            self.payload = payload
            self.value = value
        }

        init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
            self = try decoder.container(keyedBy: DataKey.self) { container throws(DecodingError) in
                try container.decode(
                    to: DataAndValue.init,
                    (
                        (.payload, .decode(Data.self)),
                        (.value, .decode(Int.self)),
                    ),
                )
            }
        }
    }

    private func decodeData(
        _ input: String,
        options: JSONDecoder.Options,
    ) throws(DecodingError) -> Data {
        try withUnsafePointer(to: options) { options throws(DecodingError) in
            try withReader(input) { reader throws(DecodingError) in
                try withUnsafeMutablePointer(to: &reader) { pointer throws(DecodingError) in
                    var parser = JSONParser(reader: pointer, options: options)
                    return try parser.decode(Data.self)
                }
            }
        }
    }

    private func decodeDataAndValue(
        _ input: String,
        options: JSONDecoder.Options,
    ) throws(DecodingError) -> DataAndValue {
        try withUnsafePointer(to: options) { options throws(DecodingError) in
            try withReader(input) { reader throws(DecodingError) in
                try withUnsafeMutablePointer(to: &reader) { pointer throws(DecodingError) in
                    var parser = JSONParser(reader: pointer, options: options)
                    return try parser.decode(DataAndValue.self)
                }
            }
        }
    }

    private func verifyDataCorrupted(
        sourceLocation: SourceLocation = #_sourceLocation,
        _ decode: () throws(DecodingError) -> Void,
    ) {
        do {
            try decode()
            Issue.record("Expected a data corruption error", sourceLocation: sourceLocation)
        } catch {
            guard case .dataCorrupted = error else {
                Issue.record(
                    "Expected a data corruption error, received \(error)",
                    sourceLocation: sourceLocation,
                )
                return
            }
        }
    }

    // MARK: - base64

    @Test
    private func `base64 decodes a Base64 string`() throws {
        let data = try decodeData(
            #""aGVsbG8=""#,
            options: .init(dataDecodingStrategy: .base64),
        )

        #expect(data == Data("hello".utf8))
    }

    @Test
    private func `base64 is the default strategy`() throws {
        let data = try decodeData(#""aGVsbG8=""#, options: .init())

        #expect(data == Data("hello".utf8))
    }

    @Test
    private func `base64 rejects an invalid string`() {
        verifyDataCorrupted { () throws(DecodingError) -> Void in
            _ = try decodeData(
                #""aGVsbG8""#,
                options: .init(dataDecodingStrategy: .base64),
            )
        }
    }

    @Test
    private func `base64 rejects a non-string value`() {
        do {
            _ = try decodeData("123", options: .init(dataDecodingStrategy: .base64))
            Issue.record("Expected a type mismatch error")
        } catch {
            guard case .typeMismatch(let expected, _) = error else {
                Issue.record("Expected a type mismatch error, received \(error)")
                return
            }
            #expect(expected is String.Type)
        }
    }

    // MARK: - deferredToData

    @Test
    private func `deferredToData decodes an array of bytes`() throws {
        let data = try decodeData(
            "[1, 2, 3, 255]",
            options: .init(dataDecodingStrategy: .deferredToData),
        )

        #expect(data == Data([1, 2, 3, 255]))
    }

    @Test
    private func `deferredToData rejects a byte out of range`() {
        verifyDataCorrupted { () throws(DecodingError) -> Void in
            _ = try decodeData(
                "[256]",
                options: .init(dataDecodingStrategy: .deferredToData),
            )
        }
    }

    @Test
    private func `deferredToData rejects a non-array value`() {
        verifyDataCorrupted { () throws(DecodingError) -> Void in
            _ = try decodeData(
                #""aGVsbG8=""#,
                options: .init(dataDecodingStrategy: .deferredToData),
            )
        }
    }

    // MARK: - custom

    @Test
    private func `custom decodes data with the given closure`() throws {
        let options = JSONDecoder.Options(
            dataDecodingStrategy: .custom { decoder throws(DecodingError) in
                let string = try decoder.decode(String.self)
                guard let data = Data(base64Encoded: string) else {
                    throw DecodingError.dataCorrupted(
                        .init(
                            codingPath: .init(),
                            debugDescription: "Invalid Base64: \(string)",
                        )
                    )
                }
                return data
            })

        let data = try decodeData(#""aGVsbG8=""#, options: options)

        #expect(data == Data("hello".utf8))
    }

    @Test
    private func `custom advances the decoder`() throws {
        let options = JSONDecoder.Options(
            dataDecodingStrategy: .custom { decoder throws(DecodingError) in
                let string = try decoder.decode(String.self)
                guard let data = Data(base64Encoded: string) else {
                    throw
                        DecodingError
                        .dataCorrupted(
                            .init(
                                codingPath: .init(),
                                debugDescription: "Invalid Base64: \(string)",
                            )
                        )
                }
                return data
            })

        let result = try decodeDataAndValue(
            #"{"payload": "aGVsbG8=", "value": 7}"#,
            options: options,
        )

        #expect(result == DataAndValue(payload: Data("hello".utf8), value: 7))
    }
#endif
