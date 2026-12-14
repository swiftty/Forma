# Manual Conformance

Implement `Decodable` and `Encodable` without the macros.

## Overview

Forma declares its own ``Decodable`` and ``Encodable`` protocols. They are
separate from the standard library's `Decodable` and `Encodable`: conforming to
the standard protocol does not make a type conform to Forma's, and the macros
generate conformances to Forma's. ``JSONDecoder`` and ``JSONEncoder`` use
Forma's protocols.

A conformance decodes through a decoder that is passed as
`inout some Decoder & ~Escapable`, and reports failures as ``DecodingError``
with typed throws. Encoding mirrors this with `inout some Encoder & ~Copyable & ~Escapable`
and ``EncodingError``.

## Decode a structure

Declare a `CodingKeys` enum and decode the properties as a pack of
``ContainerValueDecoder`` values:

```swift
import Forma

struct User {
    let id: Int
    let name: String

    private enum CodingKeys: String, CodingKey {
        case id
        case name
    }
}

extension User: Decodable {
    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout Void
    ) throws(DecodingError) {
        self = try decoder.container(keyedBy: CodingKeys.self) { container throws(DecodingError) in
            try container.decode(
                to: { (id: Int, name: String) in User(id: id, name: name) },
                (
                    (.id, .decode(Int.self)),
                    (.name, .decode(String.self)),
                )
            )
        }
    }
}
```

To read a single value instead of a pack, use the convenience overload inside
the container closure:

```swift
let id = try container.decode(Int.self, forKey: .id)
```

## Decode unkeyed values

An ``UnkeyedDecodingContainer`` pairs each element with its index:

```swift
let (first, second) = try decoder.container { container throws(DecodingError) in
    try container.decode(
        to: { (first: Int, second: String) in (first, second) },
        (
            (0, .decode(Int.self)),
            (1, .decode(String.self)),
        )
    )
}
```

## Encode a structure

Keyed encoding uses ``ContainerValueEncoder`` values with labeled `key` and `value` tuples:

```swift
extension User: Encodable {
    func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        try encoder.container(keyedBy: CodingKeys.self) { container throws(EncodingError) in
            try container.encode(
                (
                    (key: .id, value: .encode(id)),
                    (key: .name, value: .encode(name)),
                )
            )
        }
    }
}
```

## Thread state with a context

A type can carry shared state through decoding by declaring a
`DecodingContext`. The associated type defaults to `Void`; `JSONDecoder` has a
`decode(_:from:with:)` overload that takes the initial context.

```swift
struct Measurement: Decodable {
    struct Context: ~Copyable {
        var unit: String
    }

    typealias DecodingContext = Context

    let value: Double
    let unit: String

    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout Context,
    ) throws(DecodingError) {
        value = try decoder.decode(Double.self)
        unit = context.unit
    }
}

var context = Measurement.Context(unit: "cm")
let measurement = try JSONDecoder().decode(Measurement.self, from: data, with: &context)
```

`Encodable` has the same mechanism through `EncodingContext` and
`encode(_:with:)`.

## Discriminated decoding

`KeyedDecodingContainer.decode(_:forKey:to:)` decodes a discriminator first and
passes the rest of the container to a closure. It is the building block for
discriminated unions: the discriminator decides which fields exist and how they
are typed.

```swift
init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
    self = try decoder.container(keyedBy: CodingKeys.self) { container throws(DecodingError) in
        try container.decode(String.self, forKey: .type) {
            type, payload throws(DecodingError) -> Shape in
            switch type {
            case "circle":
                return .circle(radius: try payload.decode(Double.self, forKey: .radius))
            default:
                throw .dataCorrupted(
                    .init(
                        codingPath: payload.codingPath,
                        debugDescription: "Unknown shape type \(type)"
                    )
                )
            }
        }
    }
}
```

The JSON container replays the remaining values, so payload fields may appear
before the discriminator in the source document. Unknown keys are skipped.

## Deferred decoding

``Deferred`` postpones decoding of a value until the enclosing decode finishes.
With the JSON decoder it captures the source range instead of decoding eagerly,
which keeps recursive documents from growing the call stack:

```swift
struct Node: Decodable {
    var value: Int
    var children: Deferred<[Node]>?

    private enum CodingKeys: String, CodingKey {
        case value
        case children
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        let decoded = try decoder.container(keyedBy: CodingKeys.self) { container throws(DecodingError) in
            try container.decode(
                to: { (value: Int, children: Deferred<[Node]>?) in (value, children) },
                (
                    (.value, .decode(Int.self)),
                    (.children, .decode(Deferred<[Node]>?.self)),
                )
            )
        }
        self.value = decoded.0
        self.children = decoded.1
    }
}
```

Read `children?.value` after `JSONDecoder` returns. Decoders without deferred
support decode the value eagerly.
