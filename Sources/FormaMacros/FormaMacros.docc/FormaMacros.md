# ``FormaMacros``

The `@Decodable`, `@Encodable` and `@Codable` macros.

## Overview

`FormaMacros` declares the macros that generate conformances to Forma's
`Decodable` and `Encodable` protocols. The `Forma` library product re-exports
this module, so you normally import `Forma` rather than `FormaMacros`.

```swift
import Forma

@Codable
struct User {
    let id: Int
    let name: String
}
```

The macro implementations live in the `FormaMacroPlugin` compiler plugin, which
is loaded by the `Macros` trait of the `Forma` package.

## Topics

### Macros

- ``Codable(keyStrategy:)``
- ``Decodable(keyStrategy:)``
- ``Encodable(keyStrategy:)``

### Types

- ``CodingKeyStrategy``
