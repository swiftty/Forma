public import struct Foundation::CGFloat
public import struct Foundation::Data
public import struct Foundation::Date
public import FormaCore

extension JSONParser {

    @inlinable
    @_lifetime(copy self)
    package mutating func container<Key: CodingKey>(
        keyedBy type: Key.Type
    ) throws(DecodingError) -> AnyKeyedDecodingContainer<Key> {
        try reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

        return AnyKeyedDecodingContainer(
            JSONKeyedDecodingContainer(session: session)
        )
    }
}

@usableFromInline
struct JSONKeyedDecodingContainer: _RawKeyedDecodingContainer, ~Escapable {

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

    /// Whether the session's key decoding strategy uses the default keys.
    ///
    /// Resolved once at container creation instead of on every field.
    @usableFromInline
    let usesDefaultKeys: Bool

    /// Whether the session's key decoding strategy converts from snake case.
    @usableFromInline
    let usesSnakeCase: Bool

    @usableFromInline
    @_lifetime(immortal)
    init(session: consuming JSONParser.Session) {
        self.session = session
        self.isInitial = true
        switch session.options.pointee.keyDecodingStrategy {
        case .useDefaultKeys:
            self.usesDefaultKeys = true
            self.usesSnakeCase = false
        case .convertFromSnakeCase:
            self.usesDefaultKeys = false
            self.usesSnakeCase = true
        case .custom:
            self.usesDefaultKeys = false
            self.usesSnakeCase = false
        }
    }

    @inlinable
    @_lifetime(immortal)
    mutating func nextRawField() throws(DecodingError) -> _RawDecodingField? {
        // `self` is ~Escapable, so the shared session is copied into a local
        // before mutating the reader. The reader is written back at each
        // return point instead of with a `defer`, keeping `reader` in a
        // plain local.
        let session = self.session
        var reader = session.reader.pointee

        guard
            try reader.expectDictionaryInfix(initial: isInitial)
                >> .dataCorrupted(codingPath: session.codingPath)
        else {
            session.reader.pointee = reader
            return nil
        }
        isInitial = false

        // Fast path: decode the key into the session's scratch buffer
        // without going through `parseStringOrIdentifierRange()`, and derive
        // the integer value from the decoded bytes instead of re-parsing the
        // string. The fallback below handles escaped, non-ASCII, unquoted and
        // over-long keys, restoring the cursor on failure.
        if usesDefaultKeys {
            let keyStart = reader.cursor
            if let keyRange = reader.parsePlainASCIIKeyRange() {
                try reader.expectDictionaryKeySeparator()
                    >> .dataCorrupted(codingPath: session.codingPath)
                let bytes = reader.source.bytes
                let base = bytes.bindMemory(to: UInt8.self).baseAddress!
                let count = keyRange.count
                let keyString = _stringFromASCIIBytes(base.advanced(by: keyRange.lowerBound), count: count)
                let keyBase = base.advanced(by: keyRange.lowerBound)
                session.reader.pointee = reader
                return _RawDecodingField(
                    key: AnyCodingKey(
                        stringValue: keyString,
                        intValue: _parseIntValue(keyBase, count: count),
                    )
                )
            }
            reader.cursor = keyStart
        }

        if usesDefaultKeys || usesSnakeCase {
            let keyStart = reader.cursor
            let rawKeyBuffer = session.keyScratch
            if let count = reader.parseKeyBytes(into: rawKeyBuffer) {
                let finalCount =
                    usesSnakeCase
                    ? lowerCamelCaseBytes(in: rawKeyBuffer, count: count)
                    : count
                if let finalCount {
                    try reader.expectDictionaryKeySeparator()
                        >> .dataCorrupted(codingPath: session.codingPath)
                    let bytes = rawKeyBuffer[0..<finalCount].bindMemory(to: UInt8.self)
                    // The integer value is derived from the decoded bytes
                    // instead of re-parsing the string; `AnyKeyedDecodingContainer`
                    // converts the hint key into the concrete `Key`.
                    session.reader.pointee = reader
                    return _RawDecodingField(
                        key: AnyCodingKey(
                            stringValue: String(decoding: bytes, as: UTF8.self),
                            intValue: _parseIntValue(bytes.baseAddress!, count: finalCount),
                        )
                    )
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

        let keyDecodingStrategy = session.options.pointee.keyDecodingStrategy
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
        session.reader.pointee = reader
        return _RawDecodingField(key: hintKey)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func skipRawField(_ field: consuming _RawDecodingField) throws(DecodingError) {
        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }
        try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decodeRawField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: consuming _RawDecodingField,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context {
        let key = field.key

        if let key = key {
            // The reader is already at the start of this field's value, so the
            // value is decoded in the same pass that scanned the key: no
            // `skipValue()` replay and no seek back to a buffered range.
            session.push(.init(key: key))
            defer { session.pop() }

            var parser = JSONParser(session: session)
            return try Value.init(from: &parser, context: &context)
        } else {
            var parser = JSONParser(session: session)
            return try Value.init(from: &parser, context: &context)
        }
    }

    // MARK: - primitive field overloads

    /// Decodes a primitive field directly through the parser, without the
    /// `Decodable` indirection of the generic `decodeField(_:as:with:)`.
    /// The concrete type is known here, so the primitive parse inlines
    /// instead of dispatching through the `Decoder` witness.
    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func _decodePrimitiveField<Value: Decodable & ~Copyable>(
        _ field: consuming _RawDecodingField,
        as type: Value.Type,
        pushCodingPath: Bool = false,
    ) throws(DecodingError) -> Value where Value.DecodingContext == Void {
        let key = field.key

        var parser = JSONParser(session: session)
        if pushCodingPath {
            // Date and Data decoding can invoke user-supplied closures that
            // may observe `decoder.codingPath`, so the component is pushed
            // for them as in the generic form.
            if let key = key {
                session.push(.init(key: key))
                defer { session.pop() }
                return try parser.decode(type)
            }
            return try parser.decode(type)
        }

        // The coding path component is not pushed for the successful parse:
        // a primitive parse never observes `decoder.codingPath`, and the
        // push/pop pair costs more than the parse itself. Errors get the
        // component appended instead, so error paths report the same path
        // as the generic `decodeField(_:as:with:)`.
        do {
            return try parser.decode(type)
        } catch {
            if let key {
                throw error.appending(.init(key: key))
            }
            throw error
        }
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Bool.Type) throws(DecodingError) -> Bool
    {
        try _decodePrimitiveField(field, as: Bool.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int.Type) throws(DecodingError) -> Int {
        try _decodePrimitiveField(field, as: Int.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int8.Type) throws(DecodingError) -> Int8
    {
        try _decodePrimitiveField(field, as: Int8.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int16.Type) throws(DecodingError)
        -> Int16
    {
        try _decodePrimitiveField(field, as: Int16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int32.Type) throws(DecodingError)
        -> Int32
    {
        try _decodePrimitiveField(field, as: Int32.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int64.Type) throws(DecodingError)
        -> Int64
    {
        try _decodePrimitiveField(field, as: Int64.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Int128.Type) throws(DecodingError)
        -> Int128
    {
        try _decodePrimitiveField(field, as: Int128.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt.Type) throws(DecodingError) -> UInt
    {
        try _decodePrimitiveField(field, as: UInt.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt8.Type) throws(DecodingError)
        -> UInt8
    {
        try _decodePrimitiveField(field, as: UInt8.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt16.Type) throws(DecodingError)
        -> UInt16
    {
        try _decodePrimitiveField(field, as: UInt16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt32.Type) throws(DecodingError)
        -> UInt32
    {
        try _decodePrimitiveField(field, as: UInt32.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt64.Type) throws(DecodingError)
        -> UInt64
    {
        try _decodePrimitiveField(field, as: UInt64.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: UInt128.Type) throws(DecodingError)
        -> UInt128
    {
        try _decodePrimitiveField(field, as: UInt128.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Float.Type) throws(DecodingError)
        -> Float
    {
        try _decodePrimitiveField(field, as: Float.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Double.Type) throws(DecodingError)
        -> Double
    {
        try _decodePrimitiveField(field, as: Double.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: CGFloat.Type) throws(DecodingError)
        -> CGFloat
    {
        try _decodePrimitiveField(field, as: CGFloat.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Float16.Type) throws(DecodingError)
        -> Float16
    {
        try _decodePrimitiveField(field, as: Float16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: String.Type) throws(DecodingError)
        -> String
    {
        try _decodePrimitiveField(field, as: String.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Date.Type) throws(DecodingError) -> Date
    {
        try _decodePrimitiveField(field, as: Date.self, pushCodingPath: true)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeRawField(_ field: consuming _RawDecodingField, as type: Data.Type) throws(DecodingError) -> Data
    {
        try _decodePrimitiveField(field, as: Data.self, pushCodingPath: true)
    }

}

/// Parses an integer key from decoded key bytes, mirroring `Int(stringValue)`
/// for the keys `AnyCodingKey` is built from.
@inlinable
@inline(always)
func _parseIntValue(_ base: UnsafePointer<UInt8>, count: Int) -> Int? {
    var index = 0
    var sign = 1
    if index < count, base[index] == UInt8(ascii: "-") {
        sign = -1
        index += 1
    } else if index < count, base[index] == UInt8(ascii: "+") {
        index += 1
    }
    // Most keys are not numeric: bail out on the first byte instead of
    // scanning the whole key for digits.
    guard index < count, base[index] >= UInt8(ascii: "0"), base[index] <= UInt8(ascii: "9") else {
        return nil
    }
    var value = 0
    while index < count {
        guard base[index] >= UInt8(ascii: "0"), base[index] <= UInt8(ascii: "9") else {
            return nil
        }
        value = value &* 10 &+ Int(base[index] - UInt8(ascii: "0"))
        index += 1
    }
    return sign * value
}

/// Creates a String from key bytes already verified to be ASCII.
@inlinable
@inline(always)
func _stringFromASCIIBytes(_ base: UnsafePointer<UInt8>, count: Int) -> String {
    String(decoding: UnsafeBufferPointer(start: base, count: count), as: UTF8.self)
}
