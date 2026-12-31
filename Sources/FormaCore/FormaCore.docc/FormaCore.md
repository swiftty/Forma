# ``FormaCore``

The core protocols and containers behind Forma.

## Overview

`FormaCore` declares Forma's own ``Decodable`` and ``Encodable`` protocols, the
``Decoder`` and ``Encoder`` abstractions, and the container types used to decode
and encode values. Format implementations such as `FormaJSON` build on this
module.

The `Forma` library product re-exports this module, so you normally import
`Forma` rather than `FormaCore`.

## Topics

### Protocols

- ``Decodable``
- ``Encodable``
- ``Decoder``
- ``Encoder``

### Containers

- ``KeyedDecodingContainer``
- ``KeyedDecodingField``
- ``UnkeyedDecodingContainer``
- ``KeyedEncodingContainer``
- ``UnkeyedEncodingContainer``
- ``AnyKeyedDecodingContainer``
- ``AnyUnkeyedDecodingContainer``
- ``AnyKeyedEncodingContainer``
- ``AnyUnkeyedEncodingContainer``
- ``ContainerValueDecoder``
- ``ContainerValueEncoder``

### Errors and Coding Paths

- ``DecodingError``
- ``EncodingError``
- ``CodingPath``
- ``ErrorLocation``

### Deferred Decoding

- ``Deferred``
