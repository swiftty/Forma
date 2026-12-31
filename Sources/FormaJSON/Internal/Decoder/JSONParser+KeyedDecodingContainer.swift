#if SupportJSON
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

        @usableFromInline
        @_lifetime(immortal)
        init(session: consuming JSONParser.Session) {
            self.session = session
        }

        @inlinable
        @_lifetime(self: copy self)
        mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
            with context: inout Context,
            to body: (repeat each T) -> U,
            _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Context>)),
        ) throws(DecodingError) -> U {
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
                                            .stringKey(String(decoding: keyBytes, as: UTF8.self)),
                                        ),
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
            var reader = session.reader.pointee
            defer { session.reader.pointee = reader }

            // ``Decoder/container(keyedBy:body:)`` has already consumed the
            // opening brace of the object.
            var values: [AnyCodingKey: Range<Cursor>] = [:]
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
                    if key != nil {
                        values[hintKey] = valueStart..<reader.cursor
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
    struct DeferredJSONKeyedDecodingContainer<Key: CodingKey>: KeyedDecodingContainer, ~Escapable {

        @inlinable
        @inline(always)
        var codingPath: CodingPath {
            session.codingPath
        }

        @usableFromInline
        let session: JSONParser.Session

        @usableFromInline
        let values: [AnyCodingKey: Range<Cursor>]

        @usableFromInline
        let end: Cursor

        @usableFromInline
        @_lifetime(immortal)
        init(
            session: JSONParser.Session,
            values: [AnyCodingKey: Range<Cursor>],
            end: Cursor,
        ) {
            self.session = session
            self.values = values
            self.end = end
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

        @usableFromInline
        func _decodeValue<Value, Context: ~Copyable & ~Escapable>(
            _ key: Key,
            _ decoder: ContainerValueDecoder<Value, Context>,
            _ context: inout Context,
        ) throws(DecodingError) -> Value {
            let hintKey = AnyCodingKey(key)

            guard let range = values[hintKey] else {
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
#endif
