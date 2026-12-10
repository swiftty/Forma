#if SupportJSON
    extension JSONGenerator {

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func container<Key: CodingKey, T: ~Copyable>(
            keyedBy type: Key.Type,
            body: (inout AnyKeyedEncodingContainer<Key>) throws(EncodingError) -> T,
        ) throws(EncodingError) -> T {
            let start = session.writer.count
            session.writer.writeObjectBeginning()

            var container = AnyKeyedEncodingContainer(
                JSONKeyedEncodingContainer<Key>(session: session)
            )
            let result = try body(&container)

            session.writer.writeObjectEnd(
                hasElements: session.writer.count > start + 1,
                prettyPrinted: session.isPrettyPrinted,
            )
            return result
        }
    }

    @usableFromInline
    struct JSONKeyedEncodingContainer<Key: CodingKey>: KeyedEncodingContainer, ~Escapable {

        @inlinable
        @inline(always)
        var codingPath: CodingPath {
            session.codingPath
        }

        @usableFromInline
        let session: JSONGenerator.Session

        @usableFromInline
        var isInitial: Bool

        @usableFromInline
        @_lifetime(immortal)
        init(session: JSONGenerator.Session) {
            self.session = session
            self.isInitial = true
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func encode<Context: ~Copyable & ~Escapable, T>(
            with context: inout Context,
            _ prop: (key: Key, value: ContainerValueEncoder<T, Context>),
        ) throws(EncodingError) {
            try encodeElement(key: prop.key, encode: prop.value.encode, context: &context)
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func encode<Context: ~Copyable & ~Escapable, each T>(
            with context: inout Context,
            _ props: (repeat (key: Key, value: ContainerValueEncoder<each T, Context>)),
        ) throws(EncodingError) {
            if session.isSortedKeys {
                typealias ElementEncoder =
                    (inout any Encoder & ~Copyable & ~Escapable, inout Context) throws(EncodingError) -> Void
                var entries: [(key: Key, encode: ElementEncoder)] = []
                repeat entries.append(((each props).key, (each props).value.encode))
                entries.sort { session.convertedKey($0.key).stringValue < session.convertedKey($1.key).stringValue }

                for entry in entries {
                    try encodeElement(key: entry.key, encode: entry.encode, context: &context)
                }
            } else {
                repeat try encodeElement(
                    key: (each props).key,
                    encode: (each props).value.encode,
                    context: &context,
                )
            }
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func encodeElement<Context: ~Copyable & ~Escapable>(
            key: Key,
            encode: (inout any Encoder & ~Copyable & ~Escapable, inout Context) throws(EncodingError) -> Void,
            context: inout Context,
        ) throws(EncodingError) {
            session.writer.writeElementSeparator(initial: isInitial, prettyPrinted: session.isPrettyPrinted)
            isInitial = false

            let codingKey = session.convertedKey(key)
            session.writer.writeString(codingKey.stringValue)
            session.writer.writeColon(prettyPrinted: session.isPrettyPrinted)

            session.codingPath.append(.init(key: codingKey))
            defer { session.codingPath.removeLast() }

            // The element encoder shares the session, so the bytes it writes
            // are visible to the enclosing generator.
            var encoder: any Encoder & ~Copyable & ~Escapable = JSONGenerator(session: session)
            try encode(&encoder, &context)
        }
    }
#endif
