# ``FormaJSON``

A JSON and JSON5 decoder and a JSON encoder for Forma.

## Overview

`FormaJSON` provides ``JSONDecoder``, which accepts both JSON and JSON5 input,
and ``JSONEncoder``, which writes standard JSON. Both build on the protocols and
containers declared in `FormaCore`.

The `Forma` library product re-exports this module when the `SupportJSON` trait
is enabled, so you normally import `Forma` rather than `FormaJSON`.

```swift
import Foundation
import Forma

let data = Data(#"{"id": 1, "name": "swift"}"#.utf8)
let user = try JSONDecoder().decode(User.self, from: data)
```

## Topics

### JSON Coding

- ``JSONDecoder``
- ``JSONEncoder``
