# ``Forma``

A JSON and JSON5 decoder and a JSON encoder for Swift.

## Overview

Forma provides its own ``Decodable`` and ``Encodable`` protocols together with the
``Decodable(keyStrategy:)``, ``Encodable(keyStrategy:)`` and ``Codable(keyStrategy:)``
macros. The design is borrowing-based: values flow through `inout` decoders and
encoders instead of being copied, and the protocols are `~Copyable`/`~Escapable`
so they compose with Swift's ownership features.

``JSONDecoder`` accepts both JSON and JSON5 input. JSON5 support needs no
configuration: comments, single-quoted strings, unquoted keys, trailing commas
and hexadecimal numbers are all accepted. ``JSONEncoder`` writes standard JSON.

```swift
import Foundation
import Forma

@Codable
struct User {
    let id: Int
    let name: String
}

let data = Data(#"{"id": 1, "name": "swift"}"#.utf8)
let user = try JSONDecoder().decode(User.self, from: data)
let json = try JSONEncoder().encode(user)
```

## Topics

### Essentials

- <doc:GettingStarted>

### Guides

- <doc:UsingMacros>
- <doc:ManualConformance>
- <doc:JSONOptions>

### JSON Coding

- ``JSONDecoder``
- ``JSONEncoder``

### Protocols

- ``Decodable``
- ``Encodable``
- ``Decoder``
- ``Encoder``

### Containers

- ``KeyedDecodingContainer``
- ``UnkeyedDecodingContainer``
- ``KeyedEncodingContainer``
- ``UnkeyedEncodingContainer``
- ``AnyKeyedDecodingContainer``
- ``AnyUnkeyedDecodingContainer``
- ``AnyKeyedEncodingContainer``
- ``AnyUnkeyedEncodingContainer``
- ``ContainerValueDecoder``
- ``ContainerValueEncoder``

### Macros

- ``Codable(keyStrategy:)``
- ``Decodable(keyStrategy:)``
- ``Encodable(keyStrategy:)``
- ``CodingKeyStrategy``

### Errors and Coding Paths

- ``DecodingError``
- ``EncodingError``
- ``CodingPath``
- ``ErrorLocation``

### Deferred Decoding

- ``Deferred``
