#if SupportJSON
    import Foundation

    extension JSONParser {
        @usableFromInline
        @_lifetime(self: copy self)
        package mutating func container<Key: CodingKey, T: ~Copyable>(
            keyedBy type: Key.Type,
            body: (inout AnyKeyedDecodingContainer<Key>) throws(DecodingError) -> T,
        ) throws(DecodingError) -> T {
            try reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            var container = AnyKeyedDecodingContainer<Key>(
                JSONKeyedDecodingContainer(reader: reader, session: session)
            )
            // The container keeps its progress in the shared `session`, so only
            // the cursor has to be brought back to this parser.
            defer { self.reader.cursor = session.cursor }
            return try body(&container)
        }
    }

    // MARK: - specialized forwarding

    // The protocol requirement is reached through an existential, which forces the
    // generic pack body to run without specialization (runtime tuple metadata,
    // value-witness copies and generic metadata instantiation). For the JSON
    // container the concrete type is known, and this overload is resolved
    // statically by the compiler. It re-enters the specialized implementation and
    // therefore keeps the type-erased API but restores static specialization.
    extension AnyKeyedDecodingContainer {

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        public mutating func decode<each T, U: ~Copyable>(
            to body: (repeat each T) -> U,
            _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Void>)),
        ) throws(DecodingError) -> U {
            guard var jsonContainer = inner as? JSONKeyedDecodingContainer<Key> else {
                var context: Void = ()
                return try inner.decode(with: &context, to: body, (repeat each props))
            }

            // Progress is kept in the shared `session`, so the copy returned by
            // the cast already observes every mutation and there is nothing to
            // write back into the existential.
            return try jsonContainer.decode(to: body, (repeat each props))
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        public mutating func decode<each T, U: ~Copyable>(
            with context: inout Void,
            to body: (repeat each T) -> U,
            _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Void>)),
        ) throws(DecodingError) -> U {
            guard var jsonContainer = inner as? JSONKeyedDecodingContainer<Key> else {
                return try inner.decode(with: &context, to: body, (repeat each props))
            }

            return try jsonContainer.decode(with: &context, to: body, (repeat each props))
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
        var bytes: UnsafeRawBufferPointer

        @usableFromInline
        var session: JSONParser.Session

        @usableFromInline
        @_lifetime(immortal)
        init(reader: consuming JSONReader, session: consuming JSONParser.Session) {
            self.bytes = reader.source.bytes
            self.session = session
            self.session.cursor = reader.cursor
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
            with context: inout Context,
            to body: (repeat each T) -> U,
            _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Context>)),
        ) throws(DecodingError) -> U {
            // `self` is ~Escapable, so the shared session is copied into a local
            // before the nested functions below capture it.
            let session = self.session
            var reader = JSONReader(source: Source(bytes: bytes, isKnownUTF8: session.isKnownUTF8), cursor: session.cursor)
            defer { session.cursor = reader.cursor }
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

            let keyDecodingStrategy = session.options.pointee.keyDecodingStrategy
            let usesDefaultKeys: Bool
            if case .useDefaultKeys = keyDecodingStrategy {
                usesDefaultKeys = true
            } else {
                usesDefaultKeys = false
            }

            return try withUnsafeTemporaryAllocation(
                of: Any?.self, capacity: propertyCount,
            ) { results throws(DecodingError) -> U in

                results.initialize(repeating: nil)
                defer { results.deinitialize() }

                var isInitial = true
                while try reader.expectDictionaryInfix(initial: isInitial)
                    >> .dataCorrupted(codingPath: session.codingPath)
                {
                    defer { isInitial = false }

                    let keyToken =
                        try reader.parseStringOrIdentifierRange()
                        >> .typeMismatch(expectedType: String.self, codingPath: session.codingPath)

                    // Fast path: unescaped keys under the default strategy can be
                    // compared against the property keys as raw bytes, without
                    // materializing a `String` for every key. Matching and decoding
                    // happen in a single pack expansion.
                    var separatorConsumed = false
                    if _fastPath(usesDefaultKeys), case .range(let range, false) = keyToken {
                        try reader.expectDictionaryKeySeparator()
                            >> .dataCorrupted(codingPath: session.codingPath)
                        separatorConsumed = true

                        var wildcardComponent: CodingPath.Component?
                        if isWildcard {
                            let wildcardKey =
                                try reader.source.string(of: .range(range, hasEscapes: false))
                                >> .typeMismatch(expectedType: String.self, codingPath: session.codingPath)
                            wildcardComponent = .stringKey(wildcardKey)
                        }

                        var valueParser = JSONParser(reader: reader, session: session)
                        var erasedDecoder: any Decoder & ~Escapable = valueParser
                        var position: Int?
                        var propertyIndex = 0
                        var wildcardConsumed = false
                        repeat try _matchAndDecode(
                            (each props).key,
                            (each props).value,
                            keyRange: range,
                            isWildcard: isWildcard,
                            wildcardComponent: wildcardComponent,
                            wildcardConsumed: &wildcardConsumed,
                            position: &position,
                            counter: &propertyIndex,
                            parser: &valueParser,
                            erasedDecoder: &erasedDecoder,
                            context: &context,
                            results: results,
                        )
                        reader = (erasedDecoder as! JSONParser).reader

                        if isWildcard {
                            if !wildcardConsumed {
                                try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
                            }
                            continue
                        }
                        if position != nil {
                            continue
                        }
                    }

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

                    var valueParser = JSONParser(reader: reader, session: session)
                    var erasedDecoder: any Decoder & ~Escapable = valueParser
                    var position: Int?
                    var propertyIndex = 0
                    var wildcardConsumed = false
                    repeat try _matchAndDecode(
                        (each props).key,
                        (each props).value,
                        key: key,
                        isWildcard: isWildcard,
                        wildcardComponent: .init(key: hintKey),
                        wildcardConsumed: &wildcardConsumed,
                        position: &position,
                        counter: &propertyIndex,
                        parser: &valueParser,
                        erasedDecoder: &erasedDecoder,
                        context: &context,
                        results: results,
                    )
                    reader = (erasedDecoder as! JSONParser).reader

                    if isWildcard {
                        if !wildcardConsumed {
                            try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
                        }
                    } else if position == nil {
                        try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
                    }
                }

                func cast<Ti>(
                    _ type: Key,
                    _ index: inout Int,
                    _ reader: borrowing JSONReader,
                ) throws(DecodingError) -> Ti {
                    let stored = results[index]
                    index += 1
                    if stored == nil, Ti.self == Void.self {
                        return () as! Ti
                    }
                    // A single conditional cast covers both the type check and the
                    // conversion. A missing value stays nil and therefore still fails
                    // for non-optional properties while producing nil for optionals.
                    guard let value = stored as? Ti else {
                        throw .dataCorrupted(
                            .init(
                                codingPath: session.codingPath.appending(.init(key: type)),
                                debugDescription:
                                    "Expected a value for key \(String(reflecting: type.stringValue)), but the key was not found.",
                                location: reader.location(),
                            )
                        )
                    }
                    return value
                }

                var castIndex = 0
                return body(repeat try cast((each props).key, &castIndex, reader))
            }
        }

        /// Decodes `discriminatorKey` first and replays the remaining values
        /// afterwards.
        ///
        /// The object is walked once. Every value that is not the discriminator
        /// is recorded as a byte range instead of being decoded, so the fields
        /// selected by `body` can be decoded even when they precede the
        /// discriminator in the input.
        @usableFromInline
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
            var reader = JSONReader(source: Source(bytes: bytes, isKnownUTF8: session.isKnownUTF8), cursor: session.cursor)
            defer { session.cursor = reader.cursor }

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

                    var parser = JSONParser(reader: reader, session: session)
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
                    bytes: bytes,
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
        let bytes: UnsafeRawBufferPointer

        @usableFromInline
        let session: JSONParser.Session

        @usableFromInline
        let values: [AnyCodingKey: Range<Cursor>]

        @usableFromInline
        let end: Cursor

        @usableFromInline
        @_lifetime(immortal)
        init(
            bytes: UnsafeRawBufferPointer,
            session: JSONParser.Session,
            values: [AnyCodingKey: Range<Cursor>],
            end: Cursor,
        ) {
            self.bytes = bytes
            self.session = session
            self.values = values
            self.end = end
        }

        @usableFromInline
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
                let location = Source(bytes: bytes, isKnownUTF8: session.isKnownUTF8).location(at: end)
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

            var parser = JSONParser(
                reader: JSONReader(
                    source: Source(bytes: bytes, isKnownUTF8: session.isKnownUTF8),
                    cursor: session.cursor,
                ),
                session: session,
            )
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

        @usableFromInline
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

    /// Matches a raw JSON key against one pack element and decodes it on a hit.
    @inlinable
    @inline(always)
    func _matchAndDecode<Key: CodingKey, Value, Context: ~Copyable & ~Escapable>(
        _ key: Key,
        _ decoder: ContainerValueDecoder<Value, Context>,
        keyRange: Range<Cursor>,
        isWildcard: Bool,
        wildcardComponent: CodingPath.Component?,
        wildcardConsumed: inout Bool,
        position: inout Int?,
        counter: inout Int,
        parser: inout JSONParser,
        erasedDecoder: inout any Decoder & ~Escapable,
        context: inout Context,
        results: UnsafeMutableBufferPointer<Any?>,
    ) throws(DecodingError) {
        if position == nil,
            isWildcard
                || (key.intValue == nil
                    && parser.reader.source.bytesEqual(keyRange, key.stringValue.utf8))
        {
            position = counter
            parser.session.push(isWildcard ? wildcardComponent! : .init(key: key))
            defer { parser.session.pop() }
            let before = (erasedDecoder as! JSONParser).reader.cursor
            results[counter] = try decoder(&erasedDecoder, with: &context) as Any
            if isWildcard {
                wildcardConsumed = (erasedDecoder as! JSONParser).reader.cursor != before
            }
        }
        counter += 1
    }

    /// Matches a materialized key against one pack element and decodes it on a hit.
    @inlinable
    @inline(always)
    func _matchAndDecode<Key: CodingKey, Value, Context: ~Copyable & ~Escapable>(
        _ propertyKey: Key,
        _ decoder: ContainerValueDecoder<Value, Context>,
        key: Key,
        isWildcard: Bool,
        wildcardComponent: CodingPath.Component?,
        wildcardConsumed: inout Bool,
        position: inout Int?,
        counter: inout Int,
        parser: inout JSONParser,
        erasedDecoder: inout any Decoder & ~Escapable,
        context: inout Context,
        results: UnsafeMutableBufferPointer<Any?>,
    ) throws(DecodingError) {
        if position == nil,
            isWildcard
                || (propertyKey.stringValue == key.stringValue
                    && propertyKey.intValue == key.intValue)
        {
            position = counter
            parser.session.push(isWildcard ? wildcardComponent! : .init(key: propertyKey))
            defer { parser.session.pop() }
            let before = (erasedDecoder as! JSONParser).reader.cursor
            results[counter] = try decoder(&erasedDecoder, with: &context) as Any
            if isWildcard {
                wildcardConsumed = (erasedDecoder as! JSONParser).reader.cursor != before
            }
        }
        counter += 1
    }
#endif
