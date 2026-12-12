public import protocol Swift::Decodable
public import protocol Swift::Decoder
public import protocol Swift::Encodable
public import protocol Swift::Encoder

extension KeyValuePairs: @retroactive Swift::Decodable
where Key: CodingKeyRepresentable & Hashable & Swift::Decodable, Value: Swift::Decodable {

    public init(from decoder: any Decoder) throws {
        let dict = try [Key: Value].init(from: decoder)

        let f = unsafeBitCast(
            KeyValuePairs<Key, Value>.init(dictionaryLiteral:) as ((Key, Value)...) -> KeyValuePairs<Key, Value>,
            to: (([(Key, Value)]) -> KeyValuePairs<Key, Value>).self,
        )

        self = f(Array(dict))
    }
}

extension KeyValuePairs: @retroactive Swift::Encodable
where Key: CodingKeyRepresentable & Hashable & Swift::Encodable, Value: Swift::Encodable {

    public func encode(to encoder: any Swift::Encoder) throws {
        var dictionary: [Key: Value] = [:]
        dictionary.reserveCapacity(count)
        for (key, value) in self {
            dictionary[key] = value
        }

        try dictionary.encode(to: encoder)
    }
}

extension KeyValuePairs where Key: Equatable {
    subscript(key: Key) -> Value? {
        first(where: { $0.key == key })?.value
    }
}
