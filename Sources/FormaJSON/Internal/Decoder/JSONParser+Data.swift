#if SupportJSON
    public import struct Foundation::Data
    public import FormaCore

    package extension JSONParser {
        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode(_: Data.Type) throws(DecodingError) -> Data {
            switch session.options.pointee.dataDecodingStrategy {
            case .deferredToData:
                return Data(try decode([UInt8].self))

            case .base64:
                let string = try decode(String.self)
                guard let data = Data(base64Encoded: string) else {
                    throw .dataCorrupted(
                        .init(
                            codingPath: session.codingPath,
                            debugDescription: "Encountered Data is not valid Base64.",
                            location: reader.location(),
                        )
                    )
                }
                return data

            case .custom(let custom):
                return try withAnyDecoder { decoder throws(DecodingError) in
                    try custom(&decoder)
                }
            }
        }
    }
#endif
