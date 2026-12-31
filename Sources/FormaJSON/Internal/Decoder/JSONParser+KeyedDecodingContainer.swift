import Foundation
public import FormaCore

extension JSONParser {
    @inlinable
    @_lifetime(self: copy self)
    package mutating func container<Key: CodingKey, T: ~Copyable>(
        keyedBy type: Key.Type,
        body: (inout AnyKeyedDecodingContainer<Key>) throws(DecodingError) -> T,
    ) throws(DecodingError) -> T {
        try reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

        var container = AnyKeyedDecodingContainer<Key>(
            JSONKeyedDecodingContainer(session: session)
        )
        return try body(&container)
    }

    @inlinable
    @_lifetime(copy self)
    package mutating func container<Key: CodingKey>(
        keyedBy type: Key.Type
    ) throws(DecodingError) -> AnyKeyedDecodingContainer<Key> {
        try reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

        var raw = JSONKeyedDecodingContainer<Key>(session: session)
        try raw.bufferValues()
        return AnyKeyedDecodingContainer(raw)
    }
}

@usableFromInline
struct JSONKeyedDecodingContainer<Key: CodingKey>: SingleElementKeyedDecodingContainer, ~Escapable {

    @inlinable
    @inline(always)
    var codingPath: CodingPath {
        session.codingPath
    }

    @usableFromInline
    var session: JSONParser.Session

    /// Value ranges indexed by the first single-element decode.
    ///
    /// The whole-pack method below walks the object once and decodes values
    /// as it goes. Single-element decodes instead record every value's byte
    /// range first, then decode from the recorded range, so each property
    /// only pays for parsing its own value.
    /// Converted key bytes concatenated in one array, with one entry per
    /// buffered value.
    ///
    /// Keeping the bytes avoids materializing a `String` (and an
    /// `AnyCodingKey`) for every key in the object.
    @usableFromInline
    var bufferedKeyBytes: [UInt8]?

    @usableFromInline
    struct BufferedEntry {
        @usableFromInline
        var offset: Int

        @usableFromInline
        var count: Int

        @usableFromInline
        var intValue: Int?

        @usableFromInline
        var range: Range<Cursor>

        @usableFromInline
        var key: Key?

        @usableFromInline
        var hintKey: AnyCodingKey
    }

    @usableFromInline
    var bufferedEntries: [BufferedEntry]?

    @usableFromInline
    var bufferedEnd: Cursor?

    /// The index of the next field returned by ``nextField()``.
    @usableFromInline
    var fieldIndex: Int

    /// The type-erased decoder used by single-element decodes.
    ///
    /// Created lazily and shared across properties, so decoding a value
    /// goes through the existential overload of `ContainerValueDecoder`
    /// instead of boxing a fresh `JSONParser` into an existential (and
    /// casting it back) for every property.
    @usableFromInline
    var bufferedDecoder: (any Decoder & ~Escapable)?

    @usableFromInline
    @_lifetime(immortal)
    init(session: consuming JSONParser.Session) {
        self.session = session
        self.bufferedKeyBytes = nil
        self.bufferedEntries = nil
        self.bufferedEnd = nil
        self.fieldIndex = 0
        self.bufferedDecoder = nil
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func nextField() -> KeyedDecodingField<Key>? {
        guard let entries = bufferedEntries, fieldIndex < entries.count else {
            return nil
        }
        let index = fieldIndex
        fieldIndex += 1
        return KeyedDecodingField(key: entries[index].key, index: index)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func skipField(_ field: KeyedDecodingField<Key>) throws(DecodingError) {
        guard bufferedEntries?.indices.contains(field._index) == true else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "The field does not belong to this container.",
                    location: session.reader.pointee.location(),
                )
            )
        }
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: KeyedDecodingField<Key>,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context {
        guard let key = field._key, let entries = bufferedEntries, entries.indices.contains(field._index)
        else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "The field does not belong to this container.",
                    location: session.reader.pointee.location(),
                )
            )
        }
        let entry = entries[field._index]
        let saved = session.cursor
        defer { session.cursor = saved }
        session.cursor = entry.range.lowerBound
        session.push(.init(key: key))
        defer { session.pop() }

        var parser = JSONParser(session: session)
        let value = try Value.init(from: &parser, context: &context)
        guard parser.reader.cursor <= entry.range.upperBound else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription:
                        "The decoder for key \(String(reflecting: entry.hintKey.stringValue)) read past the end of its value.",
                    location: parser.reader.location(),
                )
            )
        }
        return value
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decode<Value, Context: ~Copyable & ~Escapable>(
        _ decoder: ContainerValueDecoder<Value, Context>,
        forKey key: Key,
        with context: inout Context,
    ) throws(DecodingError) -> Value {
        if bufferedEntries == nil {
            try bufferValues()
        }
        return try _decodeBufferedValue(key, decoder, &context)
    }

    /// Records the byte range of every value in the object, leaving the
    /// reader at the closing brace.
    ///
    /// Entries stay in an array: an object usually has only a few keys, so
    /// a linear lookup beats hashing every key twice.
    @usableFromInline
    @_lifetime(self: copy self)
    mutating func bufferValues() throws(DecodingError) {
        let session = self.session
        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }

        var keyBytes: [UInt8] = []
        var entries: [BufferedEntry] = []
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
        let rawKeyCapacity = 128
        var isInitial = true
        try withUnsafeTemporaryAllocation(
            byteCount: rawKeyCapacity,
            alignment: 1,
        ) { rawKeyBuffer throws(DecodingError) -> Void in
            while try reader.expectDictionaryInfix(initial: isInitial)
                >> .dataCorrupted(codingPath: session.codingPath)
            {
                defer { isInitial = false }

                // Fast path: decode the key into a stack buffer and copy
                // the bytes into the entry store, without materializing a
                // `String` or going through `parseStringOrIdentifierRange()`.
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
                            let valueStart = reader.cursor
                            try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
                            let bytes = rawKeyBuffer[0..<finalCount].bindMemory(to: UInt8.self)
                            let intValue = _parseIntValue(bytes)
                            let stringKey = String(decoding: bytes, as: UTF8.self)
                            let hintKey = AnyCodingKey(stringValue: stringKey, intValue: intValue)
                            entries.append(
                                BufferedEntry(
                                    offset: keyBytes.count,
                                    count: finalCount,
                                    intValue: intValue,
                                    range: valueStart..<reader.cursor,
                                    key: hintKey.convert(to: Key.self),
                                    hintKey: hintKey,
                                )
                            )
                            keyBytes.append(contentsOf: bytes)
                            continue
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

                let valueStart = reader.cursor
                try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
                let bytes = Array(hintKey.stringValue.utf8)
                entries.append(
                    BufferedEntry(
                        offset: keyBytes.count,
                        count: bytes.count,
                        intValue: hintKey.intValue,
                        range: valueStart..<reader.cursor,
                        key: hintKey.convert(to: Key.self),
                        hintKey: hintKey,
                    )
                )
                keyBytes.append(contentsOf: bytes)
            }
        }
        bufferedKeyBytes = keyBytes
        bufferedEntries = entries
        bufferedEnd = reader.cursor
    }

    @usableFromInline
    mutating func _decodeBufferedValue<Value, Context: ~Copyable & ~Escapable>(
        _ key: Key,
        _ decoder: ContainerValueDecoder<Value, Context>,
        _ context: inout Context,
    ) throws(DecodingError) -> Value {
        let hintKey = AnyCodingKey(stringValue: key.stringValue, intValue: key.intValue)
        guard
            let keyBytes = bufferedKeyBytes,
            let entry = bufferedEntries?.last(where: {
                // Integer keys match on the integer value; other keys match
                // on the string value, mirroring `AnyCodingKey.convert(to:)`
                // followed by a stringValue/intValue comparison.
                if let entryIntValue = $0.intValue, let intValue = key.intValue {
                    return entryIntValue == intValue
                }
                return _bytesEqual(keyBytes[$0.offset..<$0.offset + $0.count], key.stringValue)
            })
        else {
            if Value.self == Void.self {
                return () as! Value
            }
            // A missing value still yields nil for optional properties,
            // matching the regular keyed container.
            if let value = (nil as Any?) as? Value {
                return value
            }
            let location = session.reader.pointee.source.location(at: bufferedEnd ?? .zero)
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath.appending(.init(key: hintKey)),
                    debugDescription:
                        "Expected a value for key \(String(reflecting: key.stringValue)), but the key was not found.",
                    location: .init(line: location.line, column: location.column),
                )
            )
        }

        let range = entry.range
        let saved = session.cursor
        defer { session.cursor = saved }
        session.cursor = range.lowerBound
        session.push(.init(key: hintKey))
        defer { session.pop() }

        if bufferedDecoder == nil {
            bufferedDecoder = JSONParser(session: session)
        }
        var erasedDecoder = bufferedDecoder!
        let value = try decoder(&erasedDecoder, with: &context)
        bufferedDecoder = erasedDecoder
        guard session.reader.pointee.cursor <= range.upperBound else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription:
                        "The decoder for key \(String(reflecting: key.stringValue)) read past the end of its value.",
                    location: session.reader.pointee.location(),
                )
            )
        }
        return value
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decodeWildcard<Context: ~Copyable & ~Escapable>(
        with context: inout Context,
        _ decoder: ContainerValueDecoder<Void, Context>,
    ) throws(DecodingError) {
        if let entries = bufferedEntries {
            for entry in entries {
                let saved = session.cursor
                defer { session.cursor = saved }
                session.cursor = entry.range.lowerBound
                session.push(.init(key: entry.hintKey))
                defer { session.pop() }

                var parser = JSONParser(session: session)
                _ = try decoder(&parser, with: &context)
                guard parser.reader.cursor <= entry.range.upperBound else {
                    throw .dataCorrupted(
                        .init(
                            codingPath: session.codingPath,
                            debugDescription:
                                "The decoder for key \(String(reflecting: entry.hintKey.stringValue)) read past the end of its value.",
                            location: parser.reader.location(),
                        )
                    )
                }
            }
            return
        }

        // `self` is ~Escapable, so the shared session is copied into a local
        // before the loop below mutates the reader.
        let session = self.session
        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }

        var erasedDecoder: any Decoder & ~Escapable = JSONParser(session: session)
        let keyDecodingStrategy = session.options.pointee.keyDecodingStrategy
        var isInitial = true
        while try reader.expectDictionaryInfix(initial: isInitial)
            >> .dataCorrupted(codingPath: session.codingPath)
        {
            defer { isInitial = false }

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

            session.push(.init(key: hintKey))
            defer { session.pop() }

            let before = session.cursor
            session.reader.pointee = reader
            _ = try decoder(&erasedDecoder, with: &context)
            reader = session.reader.pointee

            if session.cursor == before {
                try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
            }
        }
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
        with context: inout Context,
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Context>)),
    ) throws(DecodingError) -> U {
        if bufferedEntries != nil {
            let session = self.session
            let saved = session.cursor
            defer { session.cursor = saved }
            return body(
                repeat try _decodeBufferedValue(
                    (each props).key,
                    (each props).value,
                    &context,
                )
            )
        }

        // `self` is ~Escapable, so the shared session is copied into a local
        // before the nested functions below capture it.
        let session = self.session
        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }
        // Property decoders stay in the pack and are selected while expanding
        // it, which avoids erasing each property to a closure. Results live in
        // a stack buffer: a keyed container is created for every object in the
        // document, so heap allocations here dominate small-object decoding.
        var propertyCount = 0
        repeat propertyCount += _packElementCount((each props).key)

        // A single `Void` property is the macro's wildcard decoder: it
        // receives every key and decides what to decode from the coding path.
        var isVoidProperty = false
        repeat isVoidProperty = _isVoidType((each T).self)
        let isWildcard = propertyCount == 1 && isVoidProperty

        // Integer coding keys are matched by the general path.
        var hasIntKeys = false
        repeat hasIntKeys = hasIntKeys || (each props).key.intValue != nil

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

        // Each property owns a byte slot in a single stack buffer. The
        // slots are addressed by offset instead of being boxed into `Any`,
        // which removes the dynamic casts (and their value witness calls)
        // from both the storing and the reading side.
        var slotSize = 0
        var slotAlignment = 1
        repeat _accumulateSlotLayout(
            (each T).self, size: &slotSize, alignment: &slotAlignment,
        )

        // Escaped keys are decoded into this stack buffer so they can be
        // matched against the property keys without materializing a
        // `String`. Keys that do not fit fall back to the string path.
        let rawKeyCapacity = 128
        var separatorConsumed = false

        return try withUnsafeTemporaryAllocation(
            byteCount: slotSize + propertyCount + rawKeyCapacity,
            alignment: slotAlignment,
        ) { storage throws(DecodingError) -> U in

            let initialized = UnsafeMutableBufferPointer(
                start: storage.baseAddress?.advanced(by: slotSize).assumingMemoryBound(to: Bool.self),
                count: propertyCount,
            )
            let rawKeyBuffer = UnsafeMutableRawBufferPointer(
                start: storage.baseAddress?.advanced(by: slotSize + propertyCount),
                count: rawKeyCapacity,
            )
            initialized.initialize(repeating: false)
            defer { initialized.deinitialize() }
            defer {
                var offset = 0
                var index = 0
                repeat _destroySlot(
                    (each T).self,
                    storage: storage,
                    offset: &offset,
                    initialized: initialized,
                    index: &index,
                )
            }

            // The type-erased decoder only wraps the shared session, so one
            // value serves every key instead of being rebuilt per key.
            var erasedDecoder: any Decoder & ~Escapable = JSONParser(session: session)

            var isInitial = true
            while try reader.expectDictionaryInfix(initial: isInitial)
                >> .dataCorrupted(codingPath: session.codingPath)
            {
                defer { isInitial = false }

                // Fast path: under the default or snake-case strategy the key
                // bytes are compared against the property keys without
                // materializing a `String` or `AnyCodingKey`. Unknown keys are
                // skipped directly without materializing anything.
                separatorConsumed = false
                if _fastPath((usesDefaultKeys || usesSnakeCase) && !isWildcard && !hasIntKeys) {
                    let keyStart = reader.cursor
                    if let count = reader.parseKeyBytes(into: rawKeyBuffer) {
                        let finalCount =
                            usesSnakeCase
                            ? lowerCamelCaseBytes(in: rawKeyBuffer, count: count)
                            : count
                        if let finalCount {
                            let keyBytes = UnsafeRawBufferPointer(rebasing: rawKeyBuffer[0..<finalCount])

                            try reader.expectDictionaryKeySeparator()
                                >> .dataCorrupted(codingPath: session.codingPath)
                            separatorConsumed = true

                            session.reader.pointee = reader
                            var position: Int?
                            var propertyIndex = 0
                            var wildcardConsumed = false
                            var slotOffset = 0
                            repeat try _matchAndStore(
                                (each props).key,
                                (each props).value,
                                keyBytes: keyBytes,
                                source: reader.source,
                                isWildcard: isWildcard,
                                wildcardComponent: nil,
                                wildcardConsumed: &wildcardConsumed,
                                position: &position,
                                counter: &propertyIndex,
                                session: session,
                                erasedDecoder: &erasedDecoder,
                                context: &context,
                                storage: storage,
                                offset: &slotOffset,
                                initialized: initialized,
                                lazyCodingPath: true,
                            )
                            reader = session.reader.pointee

                            if position != nil {
                                continue
                            }

                            // No property matched: skip the value without
                            // building a key string for the coding path.
                            try reader.skipValue()
                                >> .dataCorrupted(
                                    codingPath: session.codingPath.appending(
                                        .stringKey(String(decoding: keyBytes, as: UTF8.self))
                                    )
                                )
                            continue
                        }
                    }

                    // Non-ASCII snake-case keys or keys that cannot be
                    // decoded into the stack buffer use the general path.
                    reader.cursor = keyStart
                    session.reader.pointee = reader
                    separatorConsumed = false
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
                    // Only custom strategies observe the coding path, so avoid
                    // building a new path for the common strategies.
                    hintKey = AnyCodingKey(converter(session.codingPath.appending(.stringKey(stringKey))))
                }

                if !separatorConsumed {
                    try reader.expectDictionaryKeySeparator()
                        >> .dataCorrupted(codingPath: session.codingPath)
                }

                guard let key = hintKey.convert(to: Key.self) else {
                    session.push(.init(key: hintKey))
                    defer { session.pop() }
                    try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
                    continue
                }

                session.reader.pointee = reader
                var position: Int?
                var propertyIndex = 0
                var wildcardConsumed = false
                var slotOffset = 0
                repeat try _matchAndStore(
                    (each props).key,
                    (each props).value,
                    key: key,
                    isWildcard: isWildcard,
                    wildcardComponent: .init(key: hintKey),
                    wildcardConsumed: &wildcardConsumed,
                    position: &position,
                    counter: &propertyIndex,
                    session: session,
                    erasedDecoder: &erasedDecoder,
                    context: &context,
                    storage: storage,
                    offset: &slotOffset,
                    initialized: initialized,
                    lazyCodingPath: false,
                )
                reader = session.reader.pointee

                if isWildcard {
                    if !wildcardConsumed {
                        try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
                    }
                } else if position == nil {
                    try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
                }
            }

            var loadOffset = 0
            var loadIndex = 0
            return body(
                repeat try _loadSlot(
                    (each props).key,
                    storage: storage,
                    offset: &loadOffset,
                    initialized: initialized,
                    index: &loadIndex,
                    session: session,
                    state: reader,
                )
            )
        }
    }

    /// Decodes `discriminatorKey` first and replays the remaining values
    /// afterwards.
    ///
    /// The object is walked once. Every value that is not the discriminator
    /// is recorded as a byte range instead of being decoded, so the fields
    /// selected by `body` can be decoded even when they precede the
    /// discriminator in the input.
    @inlinable
    @_lifetime(self: copy self)
    mutating func decode<Context: ~Copyable & ~Escapable, Discriminator: Decodable, Result: ~Copyable>(
        with context: inout Context,
        _ type: Discriminator.Type,
        forKey discriminatorKey: Key,
        to body: (Discriminator, inout AnyKeyedDecodingContainer<Key>, inout Context) throws(DecodingError) ->
            Result,
    ) throws(DecodingError) -> Result
    where Discriminator.DecodingContext == Context {
        let session = self.session
        if let entries = bufferedEntries {
            let saved = session.cursor
            defer { session.cursor = saved }

            let end = bufferedEnd ?? session.cursor
            var discriminator: Discriminator?
            var values: [(key: AnyCodingKey, range: Range<Cursor>)] = []
            for entry in entries {
                let isDiscriminator =
                    entry.key.map {
                        $0.stringValue == discriminatorKey.stringValue
                            && $0.intValue == discriminatorKey.intValue
                    } ?? false
                if isDiscriminator {
                    session.cursor = entry.range.lowerBound
                    session.push(.init(key: entry.hintKey))
                    defer { session.pop() }
                    var parser = JSONParser(session: session)
                    discriminator = try Discriminator.init(from: &parser, context: &context)
                    guard parser.reader.cursor <= entry.range.upperBound else {
                        throw .dataCorrupted(
                            .init(
                                codingPath: session.codingPath,
                                debugDescription:
                                    "The decoder for key \(String(reflecting: entry.hintKey.stringValue)) read past the end of its value.",
                                location: parser.reader.location(),
                            )
                        )
                    }
                    continue
                }
                if let index = values.firstIndex(where: { $0.key == entry.hintKey }) {
                    values[index].range = entry.range
                } else {
                    values.append((key: entry.hintKey, range: entry.range))
                }
            }

            guard let discriminator else {
                throw .dataCorrupted(
                    .init(
                        codingPath: session.codingPath.appending(.init(key: discriminatorKey)),
                        debugDescription:
                            "Expected a value for key \(String(reflecting: discriminatorKey.stringValue)), but the key was not found.",
                        location: session.reader.pointee.location(),
                    )
                )
            }

            session.cursor = end
            var payload = AnyKeyedDecodingContainer<Key>(
                DeferredJSONKeyedDecodingContainer(
                    session: session,
                    values: values,
                    end: end,
                )
            )
            let result = try body(discriminator, &payload, &context)
            session.cursor = end
            return result
        }

        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }

        // The container has already consumed the opening brace of the object.
        var values: [(key: AnyCodingKey, range: Range<Cursor>)] = []
        var discriminator: Discriminator?

        let keyDecodingStrategy = session.options.pointee.keyDecodingStrategy
        var isInitial = true
        while try reader.expectDictionaryInfix(initial: isInitial)
            >> .dataCorrupted(codingPath: session.codingPath)
        {
            defer { isInitial = false }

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

            let valueStart = reader.cursor
            let key = hintKey.convert(to: Key.self)
            if let key,
                key.stringValue == discriminatorKey.stringValue,
                key.intValue == discriminatorKey.intValue
            {
                session.push(.init(key: hintKey))
                defer { session.pop() }

                session.reader.pointee = reader
                var parser = JSONParser(session: session)
                discriminator = try parser.decode(Discriminator.self, with: &context)
                reader = parser.reader
            } else {
                try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
                let range = valueStart..<reader.cursor
                if let index = values.firstIndex(where: { $0.key == hintKey }) {
                    values[index].range = range
                } else {
                    values.append((key: hintKey, range: range))
                }
            }
        }

        guard let discriminator else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath.appending(.init(key: discriminatorKey)),
                    debugDescription:
                        "Expected a value for key \(String(reflecting: discriminatorKey.stringValue)), but the key was not found.",
                    location: reader.location(),
                )
            )
        }

        session.cursor = reader.cursor
        var payload = AnyKeyedDecodingContainer<Key>(
            DeferredJSONKeyedDecodingContainer(
                session: session,
                values: values,
                end: reader.cursor,
            )
        )
        return try body(discriminator, &payload, &context)
    }
}

/// A keyed container that decodes values recorded as byte ranges.
///
/// ``JSONKeyedDecodingContainer`` vends it after the discriminator has been
/// decoded, giving the selected case the same decoding interface as a
/// regular container while the values are replayed from the original bytes.
@usableFromInline
struct DeferredJSONKeyedDecodingContainer<Key: CodingKey>: SingleElementKeyedDecodingContainer, ~Escapable {

    @inlinable
    @inline(always)
    var codingPath: CodingPath {
        session.codingPath
    }

    @usableFromInline
    let session: JSONParser.Session

    /// The non-discriminator fields in source order, with duplicate keys
    /// collapsed to their last value.
    @usableFromInline
    let values: [(key: AnyCodingKey, range: Range<Cursor>)]

    @usableFromInline
    let end: Cursor

    @usableFromInline
    struct FieldEntry {
        @usableFromInline
        var key: Key?

        @usableFromInline
        var hintKey: AnyCodingKey

        @usableFromInline
        var range: Range<Cursor>

        @usableFromInline
        init(key: Key?, hintKey: AnyCodingKey, range: Range<Cursor>) {
            self.key = key
            self.hintKey = hintKey
            self.range = range
        }
    }

    @usableFromInline
    var fieldEntries: [FieldEntry]?

    @usableFromInline
    var fieldIndex: Int

    @usableFromInline
    @_lifetime(immortal)
    init(
        session: JSONParser.Session,
        values: [(key: AnyCodingKey, range: Range<Cursor>)],
        end: Cursor,
    ) {
        self.session = session
        self.values = values
        self.end = end
        self.fieldEntries = nil
        self.fieldIndex = 0
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func nextField() -> KeyedDecodingField<Key>? {
        if fieldEntries == nil {
            var entries: [FieldEntry] = []
            entries.reserveCapacity(values.count)
            for value in values {
                entries.append(
                    FieldEntry(
                        key: value.key.convert(to: Key.self),
                        hintKey: value.key,
                        range: value.range,
                    )
                )
            }
            fieldEntries = entries
        }
        guard let entries = fieldEntries, fieldIndex < entries.count else {
            return nil
        }
        let index = fieldIndex
        fieldIndex += 1
        return KeyedDecodingField(key: entries[index].key, index: index)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func skipField(_ field: KeyedDecodingField<Key>) throws(DecodingError) {
        guard fieldEntries?.indices.contains(field._index) == true else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "The field does not belong to this container.",
                    location: session.reader.pointee.location(),
                )
            )
        }
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: KeyedDecodingField<Key>,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context {
        guard let key = field._key, let entries = fieldEntries, entries.indices.contains(field._index)
        else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "The field does not belong to this container.",
                    location: session.reader.pointee.location(),
                )
            )
        }
        let entry = entries[field._index]
        let saved = session.cursor
        defer { session.cursor = saved }
        session.cursor = entry.range.lowerBound
        session.push(.init(key: key))
        defer { session.pop() }

        var parser = JSONParser(session: session)
        let value = try Value.init(from: &parser, context: &context)
        guard parser.reader.cursor <= entry.range.upperBound else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription:
                        "The decoder for key \(String(reflecting: entry.hintKey.stringValue)) read past the end of its value.",
                    location: parser.reader.location(),
                )
            )
        }
        return value
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
        with context: inout Context,
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Context>)),
    ) throws(DecodingError) -> U {
        let saved = session.cursor
        defer { session.cursor = saved }
        return body(repeat try _decodeValue((each props).key, (each props).value, &context))
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decode<Value, Context: ~Copyable & ~Escapable>(
        _ decoder: ContainerValueDecoder<Value, Context>,
        forKey key: Key,
        with context: inout Context,
    ) throws(DecodingError) -> Value {
        try _decodeValue(key, decoder, &context)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decodeWildcard<Context: ~Copyable & ~Escapable>(
        with context: inout Context,
        _ decoder: ContainerValueDecoder<Void, Context>,
    ) throws(DecodingError) {
        for value in values {
            let hintKey = value.key
            let range = value.range
            let saved = session.cursor
            session.cursor = range.lowerBound
            session.push(.init(key: hintKey))

            var parser = JSONParser(session: session)
            let value: Void = try decoder(&parser, with: &context)
            _ = value
            guard parser.reader.cursor <= range.upperBound else {
                session.pop()
                session.cursor = saved
                throw .dataCorrupted(
                    .init(
                        codingPath: session.codingPath,
                        debugDescription:
                            "The decoder for key \(String(reflecting: hintKey.stringValue)) read past the end of its value.",
                        location: parser.reader.location(),
                    )
                )
            }

            session.pop()
            session.cursor = saved
        }
    }

    @usableFromInline
    func _decodeValue<Value, Context: ~Copyable & ~Escapable>(
        _ key: Key,
        _ decoder: ContainerValueDecoder<Value, Context>,
        _ context: inout Context,
    ) throws(DecodingError) -> Value {
        let hintKey = AnyCodingKey(key)

        guard let range = values.last(where: { $0.key == hintKey })?.range else {
            if Value.self == Void.self {
                return () as! Value
            }
            // A missing value still yields nil for optional properties,
            // matching the regular keyed container.
            if let value = (nil as Any?) as? Value {
                return value
            }
            let location = session.reader.pointee.source.location(at: end)
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath.appending(.init(key: hintKey)),
                    debugDescription:
                        "Expected a value for key \(String(reflecting: key.stringValue)), but the key was not found.",
                    location: .init(line: location.line, column: location.column),
                )
            )
        }

        let saved = session.cursor
        defer { session.cursor = saved }
        session.cursor = range.lowerBound
        session.push(.init(key: hintKey))
        defer { session.pop() }

        var parser = JSONParser(session: session)
        let value = try decoder(&parser, with: &context)
        guard parser.reader.cursor <= range.upperBound else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription:
                        "The decoder for key \(String(reflecting: key.stringValue)) read past the end of its value.",
                    location: parser.reader.location(),
                )
            )
        }
        return value
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decode<Context: ~Copyable & ~Escapable, Discriminator: Decodable, Result: ~Copyable>(
        with context: inout Context,
        _ type: Discriminator.Type,
        forKey key: Key,
        to body: (Discriminator, inout AnyKeyedDecodingContainer<Key>, inout Context) throws(DecodingError) ->
            Result,
    ) throws(DecodingError) -> Result
    where Discriminator.DecodingContext == Context {
        throw .dataCorrupted(
            .init(
                codingPath: session.codingPath,
                debugDescription: "Nested discriminated decoding is not supported for a deferred container.",
            )
        )
    }
}

/// Counts one element of a pack expansion.
@inlinable
@inline(always)
func _packElementCount<T>(_ value: T) -> Int {
    1
}

/// Whether a pack element is `Void`.
@inlinable
@inline(always)
func _isVoidType<T>(_ type: T.Type) -> Bool {
    type is Void.Type
}

/// Reserves the slot layout of one pack element.
@inlinable
@inline(always)
func _accumulateSlotLayout<T>(_ type: T.Type, size: inout Int, alignment: inout Int) {
    let elementAlignment = MemoryLayout<T>.alignment
    if elementAlignment > alignment {
        alignment = elementAlignment
    }
    size = (size + elementAlignment - 1) / elementAlignment * elementAlignment
    size += MemoryLayout<T>.stride
}

/// Matches a raw JSON key against one pack element and decodes it on a hit.
@inlinable
@inline(always)
func _matchAndStore<Key: CodingKey, Value, Context: ~Copyable & ~Escapable>(
    _ key: Key,
    _ decoder: ContainerValueDecoder<Value, Context>,
    keyBytes: UnsafeRawBufferPointer,
    source: Source,
    isWildcard: Bool,
    wildcardComponent: CodingPath.Component?,
    wildcardConsumed: inout Bool,
    position: inout Int?,
    counter: inout Int,
    session: JSONParser.Session,
    erasedDecoder: inout any Decoder & ~Escapable,
    context: inout Context,
    storage: UnsafeMutableRawBufferPointer,
    offset: inout Int,
    initialized: UnsafeMutableBufferPointer<Bool>,
    lazyCodingPath: Bool,
) throws(DecodingError) {
    let alignment = MemoryLayout<Value>.alignment
    offset = (offset + alignment - 1) / alignment * alignment

    guard
        position == nil,
        isWildcard
            || (key.intValue == nil
                && source.bytesEqual(keyBytes, key.stringValue))
    else {
        offset += MemoryLayout<Value>.stride
        counter += 1
        return
    }

    position = counter
    let component = isWildcard ? wildcardComponent! : CodingPath.Component(key: key)
    let pushPath = isWildcard || !lazyCodingPath
    if pushPath {
        session.push(component)
    }
    defer {
        if pushPath { session.pop() }
    }
    let before = session.cursor
    let value: Value
    do {
        value = try decoder(&erasedDecoder, with: &context)
    } catch {
        throw pushPath ? error : error.prepending(component)
    }
    let slot = storage.baseAddress!.advanced(by: offset).assumingMemoryBound(to: Value.self)
    if initialized[counter] {
        slot.deinitialize(count: 1)
    }
    slot.initialize(to: value)
    initialized[counter] = true
    if isWildcard {
        wildcardConsumed = session.cursor != before
    }
    offset += MemoryLayout<Value>.stride
    counter += 1
}

/// Matches a materialized key against one pack element and decodes it on a hit.
@inlinable
@inline(always)
func _matchAndStore<Key: CodingKey, Value, Context: ~Copyable & ~Escapable>(
    _ propertyKey: Key,
    _ decoder: ContainerValueDecoder<Value, Context>,
    key: Key,
    isWildcard: Bool,
    wildcardComponent: CodingPath.Component?,
    wildcardConsumed: inout Bool,
    position: inout Int?,
    counter: inout Int,
    session: JSONParser.Session,
    erasedDecoder: inout any Decoder & ~Escapable,
    context: inout Context,
    storage: UnsafeMutableRawBufferPointer,
    offset: inout Int,
    initialized: UnsafeMutableBufferPointer<Bool>,
    lazyCodingPath: Bool,
) throws(DecodingError) {
    let alignment = MemoryLayout<Value>.alignment
    offset = (offset + alignment - 1) / alignment * alignment

    guard
        position == nil,
        isWildcard
            || (propertyKey.stringValue == key.stringValue
                && propertyKey.intValue == key.intValue)
    else {
        offset += MemoryLayout<Value>.stride
        counter += 1
        return
    }

    position = counter
    let component = isWildcard ? wildcardComponent! : CodingPath.Component(key: propertyKey)
    let pushPath = isWildcard || !lazyCodingPath
    if pushPath {
        session.push(component)
    }
    defer {
        if pushPath { session.pop() }
    }
    let before = session.cursor
    let value: Value
    do {
        value = try decoder(&erasedDecoder, with: &context)
    } catch {
        throw pushPath ? error : error.prepending(component)
    }
    let slot = storage.baseAddress!.advanced(by: offset).assumingMemoryBound(to: Value.self)
    if initialized[counter] {
        slot.deinitialize(count: 1)
    }
    slot.initialize(to: value)
    initialized[counter] = true
    if isWildcard {
        wildcardConsumed = session.cursor != before
    }
    offset += MemoryLayout<Value>.stride
    counter += 1
}

/// Reads one property out of its slot.
@inlinable
@inline(always)
func _loadSlot<Key: CodingKey, T>(
    _ key: Key,
    storage: UnsafeMutableRawBufferPointer,
    offset: inout Int,
    initialized: UnsafeMutableBufferPointer<Bool>,
    index: inout Int,
    session: JSONParser.Session,
    state: borrowing JSONReader,
) throws(DecodingError) -> T {
    let alignment = MemoryLayout<T>.alignment
    offset = (offset + alignment - 1) / alignment * alignment

    guard initialized[index] else {
        if T.self == Void.self {
            offset += MemoryLayout<T>.stride
            index += 1
            return () as! T
        }
        throw .dataCorrupted(
            .init(
                codingPath: session.codingPath.appending(.init(key: key)),
                debugDescription:
                    "Expected a value for key \(String(reflecting: key.stringValue)), but the key was not found.",
                location: state.location(),
            )
        )
    }

    initialized[index] = false
    let value: T = storage.baseAddress!.advanced(by: offset).assumingMemoryBound(to: T.self).move()
    offset += MemoryLayout<T>.stride
    index += 1
    return value
}

/// Destroys slots that were never read out.
@inlinable
@inline(always)
func _destroySlot<T>(
    _ type: T.Type,
    storage: UnsafeMutableRawBufferPointer,
    offset: inout Int,
    initialized: UnsafeMutableBufferPointer<Bool>,
    index: inout Int,
) {
    let alignment = MemoryLayout<T>.alignment
    offset = (offset + alignment - 1) / alignment * alignment

    if initialized[index] {
        storage.baseAddress!.advanced(by: offset).assumingMemoryBound(to: T.self).deinitialize(count: 1)
    }
    offset += MemoryLayout<T>.stride
    index += 1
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

/// Whether the byte slice spells the given string.
@inlinable
@inline(always)
func _bytesEqual(_ bytes: ArraySlice<UInt8>, _ string: String) -> Bool {
    guard bytes.count == string.utf8.count else { return false }
    var index = bytes.startIndex
    for byte in string.utf8 {
        guard bytes[index] == byte else { return false }
        index += 1
    }
    return true
}
