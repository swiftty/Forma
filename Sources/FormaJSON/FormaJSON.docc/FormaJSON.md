# ``FormaJSON``

A JSON and JSON5 decoder and a JSON encoder for Forma.

## Overview

`FormaJSON` provides ``JSONDecoder``, which accepts both JSON and JSON5 input,
and ``JSONEncoder``, which writes standard JSON. Both build on the protocols and
containers declared in `FormaCore`.

`FormaJSON` is a separate library product, so import it directly for JSON
coding. Import `Forma` as well for the macros.

```swift
import Foundation
import FormaJSON

let data = Data(#"{"id": 1, "name": "swift"}"#.utf8)
let user = try JSONDecoder().decode(User.self, from: data)
```

## Topics

### JSON Coding

- ``JSONDecoder``
- ``JSONEncoder``
