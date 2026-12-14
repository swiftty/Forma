# ``FormaCore``

The core protocols, containers and JSON implementation behind Forma.

## Overview

`FormaCore` declares Forma's own ``Decodable`` and ``Encodable`` protocols, the
``Decoder`` and ``Encoder`` abstractions, the container types used to decode and
encode values, and the ``JSONDecoder`` and ``JSONEncoder`` implementations.

The `Forma` library product re-exports this module, so you normally import
`Forma` rather than `FormaCore`.

```swift
import Foundation
import Forma

let data = Data(#"{"id": 1, "name": "swift"}"#.utf8)
let user = try JSONDecoder().decode(User.self, from: data)
```

## Topics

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

### JSON Coding

- ``JSONDecoder``
- ``JSONEncoder``

### Errors and Coding Paths

- ``DecodingError``
- ``EncodingError``
- ``CodingPath``
- ``ErrorLocation``

### Deferred Decoding

- ``Deferred``
