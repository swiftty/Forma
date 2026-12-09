public protocol Encodable: ~Copyable {
    associatedtype EncodingContext: ~Copyable & ~Escapable = Void

    mutating func encode(to encoder: inout some Encoder & ~Escapable) throws(EncodingError)
}

public protocol Encoder: ~Escapable {
    var codingPath: CodingPath { get }

}
