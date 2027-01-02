# Forma

Forma provides `Decodable` and `Encodable` protocols with matching `@Decodable`,
`@Encodable` and `@Codable` macros, with a borrowing-based design that avoids
unnecessary copies. The separate `FormaJSON` product builds on those protocols to
provide a JSON and JSON5 decoder and a JSON encoder.

## Installation

Add the package as a Swift Package Manager dependency. The package provides two
library products, `Forma` and `FormaJSON`; `Forma` does not depend on `FormaJSON`.
Requires macOS 27 or later.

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

Adjust the package reference to match how you added the dependency.

The `FormaJSON` product provides `JSONDecoder` and `JSONEncoder` separately from
`Forma`, so add it when you want JSON coding.

The `Macros` trait is enabled by default and provides the `@Decodable`,
`@Encodable` and `@Codable` macros. Disable it when you only need the protocols:
the macro plugin and swift-syntax are then left out of the build.

```swift
.package(
    url: "https://github.com/swiftty/Forma.git",
    from: "0.1.0",
    traits: [],
),
```

## Quick Start

Import `Forma` for the macros and `FormaJSON` for `JSONDecoder`.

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

JSON5 input works without any extra configuration.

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

## Manual Conformance

To conform without the macro, use the keyed or unkeyed container APIs. This library's
`Decodable` is a separate protocol from the standard library's `Decodable`.

```swift
import Forma


struct User {
    let id: Int
    let name: String
}

extension User: Decodable {
    private enum CodingKeys: String, CodingKey {
        case id
        case name
    }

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

        self = User(
            id: try id.orDataCorrupted(codingPath: container.codingPath(appending: .id)),
            name: try name.orDataCorrupted(codingPath: container.codingPath(appending: .name))
        )
    }
}
```

## Running benchmarks

Unit tests and benchmarks run on `ubuntu-latest` on every push to
`main` and every pull request.

Benchmarks on the `xcode-27` runner run only on demand, because the
runner is expensive. When a pull request is opened, a bot posts an
"Actions" panel comment:

```markdown
## Actions

- [ ] Run benchmark on macOS

## Status

- Benchmark: Idle
```

To run the benchmarks, a maintainer ticks `- [ ] Run benchmark on macOS` by
editing the panel comment. The `pr-comment.yml` controller checks that
the edit is on a pull request, on the bot's panel comment, and by a
user whose repository permission is `admin` or `maintain` (verified
with the collaborators API), then dispatches `benchmark.yml` via
`workflow_dispatch` and resets the box, showing `Benchmark: Running`.
The workflow benchmarks the pull request head against `main`, comments
the results on the pull request, and reports `Success` or `Failure`
back into the panel. A fork contributor's edit never triggers the
`xcode-27` runner. (This only works once the workflows are merged to
`main`, since `issue_comment` workflows always run from the default
branch.)

## Documentation

The documentation is written with DocC. Each module has its own catalog
(`Forma`, `FormaCore`, `FormaJSON`, `FormaMacros`); the following script builds
them and merges the archives into one:

```sh
Scripts/generate-documentation.sh
```

The merged archive is written to `.build/documentation/Forma.doccarchive`.
To preview a single module:

```sh
swift package preview-documentation --target Forma
```
