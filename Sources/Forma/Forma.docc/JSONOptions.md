# Configuring JSON Coding

Customize key, date and data conversion, and output formatting.

## Decoding options

Pass ``JSONDecoder/Options`` to `JSONDecoder(options:)`:

```swift
let options = JSONDecoder.Options(
    dateDecodingStrategy: .iso8601,
    dataDecodingStrategy: .base64,
    keyDecodingStrategy: .convertFromSnakeCase,
)
let user = try JSONDecoder(options: options).decode(User.self, from: data)
```

``JSONDecoder/Options`` contains:

- `keyDecodingStrategy`: `useDefaultKeys` (default), `convertFromSnakeCase`, or `custom`,
  which receives the current ``CodingPath`` and returns a `CodingKey`.
- `dateDecodingStrategy`: `deferredToDate` (default), `secondsSince1970`,
  `millisecondsSince1970`, `iso8601`, `formatted(DateFormatter)`, or `custom`.
- `dataDecodingStrategy`: `base64` (default), `deferredToData`, or `custom`.

`convertFromSnakeCase` turns `one_two_three` into `oneTwoThree` and preserves
leading and trailing underscores. Key strategies other than `useDefaultKeys`
inspect and transform every key, which has a performance cost.

## Encoding options

Pass ``JSONEncoder/Options`` to `JSONEncoder(options:)`:

```swift
let options = JSONEncoder.Options(
    outputFormatting: [.prettyPrinted, .sortedKeys],
    keyEncodingStrategy: .convertToSnakeCase,
)
let data = try JSONEncoder(options: options).encode(user)
```

``JSONEncoder/Options`` contains:

- `outputFormatting`: an `OptionSet` with `prettyPrinted`, `sortedKeys` and
  `withoutEscapingSlashes`. The default is empty.
- `keyEncodingStrategy`: `useDefaultKeys` (default), `convertToSnakeCase`, or `custom`.
- `dateEncodingStrategy`: `deferredToDate` (default), `secondsSince1970`,
  `millisecondsSince1970`, `iso8601`, `formatted(DateFormatter)`, or `custom`.
- `dataEncodingStrategy`: `base64` (default), `deferredToData`, or `custom`.

`convertToSnakeCase` turns `oneTwoThree` into `one_two_three` and preserves
leading and trailing underscores. By default slashes are escaped (`/` becomes
`\/`) so the output can be embedded in HTML or XML; enable `withoutEscapingSlashes`
when that is not needed.

## Round-tripping keys

The decoder and encoder strategies are independent. A round trip through
`convertToSnakeCase` and `convertFromSnakeCase` restores the original key names:

```swift
let encoder = JSONEncoder(options: .init(keyEncodingStrategy: .convertToSnakeCase))
let decoder = JSONDecoder(options: .init(keyDecodingStrategy: .convertFromSnakeCase))

let data = try encoder.encode(user)
let decoded = try decoder.decode(User.self, from: data)
```
