import Foundation
public import FormaCore

extension JSONParser {

    @inlinable
    @_lifetime(copy self)
    package mutating func container<Key: CodingKey>(
        keyedBy type: Key.Type
    ) throws(DecodingError) -> AnyKeyedDecodingContainer<Key> {
        try reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

        return AnyKeyedDecodingContainer(
            JSONKeyedDecodingContainer<Key>(session: session)
        )
    }
}

@usableFromInline
struct JSONKeyedDecodingContainer<Key: CodingKey>: KeyedDecodingContainer, ~Escapable {

    @inlinable
    @inline(always)
    var codingPath: CodingPath {
        session.codingPath
    }

    @usableFromInline
    var session: JSONParser.Session

    /// Whether the next `expectDictionaryInfix` call is the first one.
    @usableFromInline
    var isInitial: Bool

    /// The index assigned to the next field returned by `nextField()`.
    @usableFromInline
    var nextIndex: Int

    /// The index of the field returned by `nextField()` whose value has
    /// not been decoded or skipped yet, if any.
    @usableFromInline
    var pendingIndex: Int?

    @usableFromInline
    @_lifetime(immortal)
    init(session: consuming JSONParser.Session) {
        self.session = session
        self.isInitial = true
        self.nextIndex = 0
        self.pendingIndex = nil
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func nextField() throws(DecodingError) -> KeyedDecodingField<Key>? {
        // `self` is ~Escapable, so the shared session is copied into a local
        // before the loop below mutates the reader.
        let session = self.session
        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }

        // A field whose value was neither decoded nor skipped is skipped
        // now, so the reader is always positioned at the next infix.
        if pendingIndex != nil {
            try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
            pendingIndex = nil
        }

        guard
            try reader.expectDictionaryInfix(initial: isInitial)
                >> .dataCorrupted(codingPath: session.codingPath)
        else {
            return nil
        }
        isInitial = false

        let keyDecodingStrategy = session.options.pointee.keyDecodingStrategy
        let usesDefaultKeys: Bool
        let usesSnakeCase: Bool
        switch keyDecodingStrategy {
        case .useDefaultKeys:
            usesDefaultKeys = true
            usesSnakeCase = false
        case .convertFromSnakeCase:
            usesDefaultKeys = false
            usesSnakeCase = true
        case .custom:
            usesDefaultKeys = false
            usesSnakeCase = false
        }

        // Fast path: decode the key into a stack buffer without going
        // through `parseStringOrIdentifierRange()`, and derive the integer
        // value from the decoded bytes instead of re-parsing the string.
        // The fallback below handles escaped, non-ASCII, unquoted and
        // over-long keys, restoring the cursor on failure.
        let parsedKey: Key? = try withUnsafeTemporaryAllocation(
            byteCount: 128,
            alignment: 1,
        ) { rawKeyBuffer throws(DecodingError) -> Key? in
            if usesDefaultKeys || usesSnakeCase {
                let keyStart = reader.cursor
                if let count = reader.parseKeyBytes(into: rawKeyBuffer) {
                    let finalCount =
                        usesSnakeCase
                        ? lowerCamelCaseBytes(in: rawKeyBuffer, count: count)
                        : count
                    if let finalCount {
                        try reader.expectDictionaryKeySeparator()
                            >> .dataCorrupted(codingPath: session.codingPath)
                        let bytes = rawKeyBuffer[0..<finalCount].bindMemory(to: UInt8.self)
                        let stringKey = String(decoding: bytes, as: UTF8.self)
                        let hintKey = AnyCodingKey(
                            stringValue: stringKey,
                            intValue: _parseIntValue(bytes),
                        )
                        return hintKey.convert(to: Key.self)
                    }
                }
                reader.cursor = keyStart
            }

            let keyToken =
                try reader.parseStringOrIdentifierRange()
                >> .typeMismatch(expectedType: String.self, codingPath: session.codingPath)

            let stringKey =
                try reader.source.string(of: keyToken)
                >> .typeMismatch(expectedType: String.self, codingPath: session.codingPath)

            let hintKey: AnyCodingKey
            switch keyDecodingStrategy {
            case .useDefaultKeys:
                hintKey = AnyCodingKey(stringValue: stringKey)

            case .convertFromSnakeCase:
                hintKey = AnyCodingKey(stringValue: stringKey.lowerCamelCaseFromSnakeCase())

            case .custom(let converter):
                hintKey = AnyCodingKey(converter(session.codingPath.appending(.stringKey(stringKey))))
            }

            try reader.expectDictionaryKeySeparator()
                >> .dataCorrupted(codingPath: session.codingPath)
            return hintKey.convert(to: Key.self)
        }

        let index = nextIndex
        nextIndex += 1
        pendingIndex = index
        return KeyedDecodingField(key: parsedKey, index: index)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func skipField(_ field: KeyedDecodingField<Key>) throws(DecodingError) {
        guard pendingIndex == field._index else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "The field does not belong to this container.",
                    location: session.reader.pointee.location(),
                )
            )
        }
        pendingIndex = nil

        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }
        try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: KeyedDecodingField<Key>,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context {
        guard let key = field._key, pendingIndex == field._index else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "The field does not belong to this container.",
                    location: session.reader.pointee.location(),
                )
            )
        }
        pendingIndex = nil

        // The reader is already at the start of this field's value, so the
        // value is decoded in the same pass that scanned the key: no
        // `skipValue()` replay and no seek back to a buffered range.
        session.push(.init(key: key))
        defer { session.pop() }

        var parser = JSONParser(session: session)
        return try Value.init(from: &parser, context: &context)
    }

}

/// Counts one element of a pack expansion.
@inlinable
@inline(always)
func _packElementCount<T>(_ value: T) -> Int {
    1
}

/// Parses an integer key from decoded key bytes, mirroring `Int(stringValue)`
/// for the keys `AnyCodingKey` is built from.
@inlinable
@inline(always)
func _parseIntValue(_ bytes: UnsafeMutableBufferPointer<UInt8>) -> Int? {
    var index = bytes.startIndex
    var sign = 1
    if index < bytes.endIndex, bytes[index] == UInt8(ascii: "-") {
        sign = -1
        index += 1
    } else if index < bytes.endIndex, bytes[index] == UInt8(ascii: "+") {
        index += 1
    }
    guard index < bytes.endIndex else { return nil }
    var value = 0
    while index < bytes.endIndex {
        guard bytes[index] >= UInt8(ascii: "0"), bytes[index] <= UInt8(ascii: "9") else {
            return nil
        }
        value = value &* 10 &+ Int(bytes[index] - UInt8(ascii: "0"))
        index += 1
    }
    return sign * value
}
