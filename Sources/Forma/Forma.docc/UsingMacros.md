# Using the Macros

Generate conformances with `@Decodable`, `@Encodable` and `@Codable`.

## Overview

The three macros generate conformances to Forma's ``Decodable`` and ``Encodable``
protocols for structures and `RawRepresentable` types. They process stored
instance properties; computed properties and static members are ignored.

- ``Decodable(keyStrategy:)`` generates ``Decodable``.
- ``Encodable(keyStrategy:)`` generates ``Encodable``.
- ``Codable(keyStrategy:)`` generates both, reusing a single `CodingKeys` enum.

```swift
import Forma

@Codable
struct User {
    let id: Int
    let name: String
    var tags: [String] = []
}
```

A value can be decoded from JSON when it conforms to ``Decodable`` and encoded
when it conforms to ``Encodable``. `@Codable` adds both conformances.

## Coding key strategies

The macros accept a `keyStrategy` parameter of type ``CodingKeyStrategy``:

- `CodingKeyStrategy/default` uses property names as-is.
- `CodingKeyStrategy/snakecased` converts lower camel case property names to lower snake case.

```swift
@Codable(keyStrategy: .snakecased)
struct User {
    let userName: String
    let createdAt: Int
}
// expects "user_name" and "created_at"
```

If the type declares its own `CodingKeys` enum, the macros use it instead of
generating one, and `keyStrategy` has no effect.

```swift
@Codable
struct User {
    let id: Int

    private enum CodingKeys: String, CodingKey {
        case id = "user_id"
    }
}
```

## Raw representable types

For a `RawRepresentable` type, including an enum with a raw type, the generated conformance
relies on the `RawRepresentable` support in FormaCore: the raw value is decoded or encoded
instead of the members.

```swift
@Codable
enum Role: String {
    case admin
    case member
}
// "admin" <-> Role.admin
```

## Nested declarations

Structures nested in another type or extension are supported. The macro declares
aliases for the property types inside the structure so that they keep resolving
in their original lexical scope.

```swift
struct Parent {
    var child: Child
}

extension Parent {
    @Codable
    struct Child {
        var value: Int
    }
}
```

## Deferred properties

Wrap a recursive property in ``Deferred`` to postpone its decoding until the
enclosing value has finished decoding:

```swift
@Codable
struct Node {
    var value: Int
    @Deferred var children: [Node]?
}
```

The JSON decoder captures the property's source range and resolves it from a
worklist after the root value is decoded, so the call stack does not grow with the
nesting depth. Read the property only after decoding has returned: accessing an
unresolved value traps. `Deferred` requires the wrapped value's decoding context
to be `Void`.
