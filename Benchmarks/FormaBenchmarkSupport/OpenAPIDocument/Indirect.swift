package import protocol Swift::Decodable
package import protocol Swift::Decoder
package import protocol Swift::Encodable
package import protocol Swift::Encoder
package import Forma

@propertyWrapper
package struct Indirect<T> {
    package var wrappedValue: T {
        get { values[0] }
        set { values[0] = newValue }
    }

    private var values: [T]

    package init(wrappedValue: T) {
        values = [wrappedValue]
    }
}

extension Indirect: CustomReflectable {
    package var customMirror: Mirror {
        Mirror(reflecting: wrappedValue)
    }
}

extension Indirect: Equatable where T: Equatable {}
extension Indirect: Hashable where T: Hashable {}

extension Indirect: CustomStringConvertible where T: CustomStringConvertible {
    package var description: String { wrappedValue.description }
}

extension Indirect: CustomDebugStringConvertible where T: CustomDebugStringConvertible {
    package var debugDescription: String { wrappedValue.debugDescription }
}

extension Indirect: Forma::Decodable where T: Forma::Decodable {
    package typealias DecodingContext = T.DecodingContext

    package init(
        from decoder: inout some Forma::Decoder & ~Escapable,
        context: inout DecodingContext,
    ) throws(Forma::DecodingError) {
        values = [try decoder.decode(T.self, with: &context)]
    }
}

extension Indirect: Swift::Decodable where T: Swift::Decodable {
    package init(from decoder: any Swift::Decoder) throws {
        values = [try T(from: decoder)]
    }
}

extension Indirect: Forma::Encodable where T: Forma::Encodable {
    package typealias EncodingContext = T.EncodingContext

    package func encode(
        to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
        with context: inout EncodingContext,
    ) throws(Forma::EncodingError) {
        try wrappedValue.encode(to: &encoder, with: &context)
    }
}

extension Indirect: Swift::Encodable where T: Swift::Encodable {
    package func encode(to encoder: any Swift::Encoder) throws {
        try wrappedValue.encode(to: encoder)
    }
}
