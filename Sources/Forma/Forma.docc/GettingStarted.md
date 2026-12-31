# Getting Started

Add Forma to your project and decode your first JSON document.

## Add the package

Declare the dependency in `Package.swift` and add the `Forma` product to your target.
Add the `FormaJSON` product as well for `JSONDecoder` and `JSONEncoder`:

```swift
// Package.swift
dependencies: [
    .package(url: "https://github.com/swiftty/Forma.git", from: "0.1.0"),
],
targets: [
    .target(
        name: "MyApp",
        dependencies: [
            .product(name: "Forma", package: "Forma"),
            .product(name: "FormaJSON", package: "Forma"),
        ]
    ),
]
```

The `Macros` trait is enabled by default and provides the
``Codable(keyStrategy:)``, ``Decodable(keyStrategy:)`` and ``Encodable(keyStrategy:)``
macros. ``JSONDecoder`` and ``JSONEncoder`` come from the `FormaJSON` product.
Disable `Macros` to leave the macro plugin and swift-syntax out of the build when
you only need the protocols:

```swift
.package(
    url: "https://github.com/swiftty/Forma.git",
    from: "0.1.0",
    traits: [],
),
```

## Decode JSON

Import `Forma` and `FormaJSON` and apply a macro to the type you want to decode:

```swift
import Foundation
import Forma
import FormaJSON

@Decodable
struct User {
    let id: Int
    let name: String
    let tags: [String]
}

let data = Data(#"{"id": 1, "name": "swift", "tags": ["a", "b"]}"#.utf8)
let user = try JSONDecoder().decode(User.self, from: data)
```

`@Decodable` generates a conformance to Forma's ``Decodable`` protocol, which
``JSONDecoder`` uses. It is not the standard library's `Decodable`; see
<doc:ManualConformance> for the difference.

## Decode JSON5

The decoder also accepts JSON5 input without any extra configuration. Decoding
the same `User`:

```swift
let data = Data(#"""
{
    // line comment
    id: 0x2a,
    name: 'swift',
    tags: ['a', 'b',],
}
"""#.utf8)

let user = try JSONDecoder().decode(User.self, from: data)
```

## Encode JSON

Use `@Encodable`, or `@Codable` to generate both conformances at once:

```swift
@Codable
struct User {
    let id: Int
    let name: String
}

let data = try JSONEncoder().encode(User(id: 1, name: "swift"))
// {"id":1,"name":"swift"}
```

## Next steps

- <doc:UsingMacros> covers the macro options and supported declarations.
- <doc:ManualConformance> shows how to conform by hand.
- <doc:JSONOptions> lists the key, date, data and formatting options.
