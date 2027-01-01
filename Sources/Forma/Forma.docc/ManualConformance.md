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

Declare a `CodingKeys` enum, then iterate the fields of the keyed container.
Unknown fields are yielded with a `nil` key and can be skipped:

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
        var container = try decoder.container(keyedBy: CodingKeys.self)

        var id: Int?
        var name: String?
        while let field = try container.nextField() {
            switch field.key {
            case .id:
                id = try container.decodeField(field, as: Int.self)
            case .name:
                name = try container.decodeField(field, as: String.self)
            case nil:
                try container.skipField(field)
            }
        }

        self.id = try id.orDataCorrupted(codingPath: container.codingPath(appending: .id))
        self.name = try name.orDataCorrupted(codingPath: container.codingPath(appending: .name))
    }
}
```

`decodeField(_:as:)` has a `with:` overload for types that use a decoding
context. `skipField(_:)` skips a field without decoding its value.
`Optional.orDataCorrupted()` unwraps a present value or throws
`DecodingError.dataCorrupted` when a required field was missing.

## Decode unkeyed values

An ``UnkeyedDecodingContainer`` iterates the elements of an array in
order, one field at a time:

```swift
var container = try decoder.container()
var first: Int?
var second: String?
while let field = try container.nextField() {
    switch field.index {
    case 0:
        first = try container.decodeField(field, as: Int.self)
    case 1:
        second = try container.decodeField(field, as: String.self)
    default:
        try container.skipField(field)
    }
}
let (first, second) = (
    try first.orDataCorrupted(codingPath: container.codingPath(appending: 0)),
    try second.orDataCorrupted(codingPath: container.codingPath(appending: 1)),
)
```

`decodeField(_:as:)` has a `with:` overload for types that use a decoding
context, just like the keyed container.

## Encode a structure

Keyed encoding obtains a container from the encoder, then encodes values one
at a time and finishes the container:

```swift
extension User: Encodable {
    func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Void,
    ) throws(EncodingError) {
        var container = try encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.finish()
    }
}
```

For values that carry an encoding context, use the `encode(_:forKey:with:)`
form and pass the context through.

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

Collect the discriminator and every field in one `nextField()` pass, then
branch on the discriminator after the loop. It is the building block for
discriminated unions: the discriminator decides which fields exist and how they
are typed.

```swift
init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
    var type: String?
    var radius: Double?

    var container = try decoder.container(keyedBy: CodingKeys.self)

    while let field = try container.nextField() {
        switch field.key {
        case .type:
            type = try container.decodeField(field, as: String.self)
        case .radius:
            radius = try container.decodeField(field, as: Double.self)
        case nil:
            try container.skipField(field)
        }
    }

    switch try type.orDataCorrupted(codingPath: container.codingPath(appending: .type)) {
    case "circle":
        self = .circle(radius: try radius.orDataCorrupted(codingPath: container.codingPath(appending: .radius)))
    case let other:
        throw .dataCorrupted(
            .init(
                codingPath: container.codingPath(appending: .type),
                debugDescription: "Unknown shape type \(other)"
            )
        )
    }
}
```

Because the branch happens after the loop, payload fields may appear before
the discriminator in the source document. Unknown keys are skipped.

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
        var container = try decoder.container(keyedBy: CodingKeys.self)
        var value: Int?
        var children: Deferred<[Node]>??
        while let field = try container.nextField() {
            switch field.key {
            case .value:
                value = try container.decodeField(field, as: Int.self)
            case .children:
                children = try container.decodeField(field, as: Deferred<[Node]>?.self)
            case nil:
                try container.skipField(field)
            }
        }
        self.value = try value.orDataCorrupted(codingPath: container.codingPath(appending: .value))
        self.children = children ?? nil
    }
}
```

Read `children?.value` after `JSONDecoder` returns. Decoders without deferred
support decode the value eagerly.
