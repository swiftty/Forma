#if SupportJSON
    extension JSONGenerator {

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func container<Key: CodingKey, T: ~Copyable>(
            keyedBy type: Key.Type,
            body: (inout AnyKeyedEncodingContainer<Key>) throws(EncodingError) -> T,
        ) throws(EncodingError) -> T {
            writer.writeObjectBeginning()

            var container = AnyKeyedEncodingContainer(
                JSONKeyedEncodingContainer<Key>(session: session)
            )
            let result = try body(&container)

            writer.writeObjectEnd()
            return result
        }
    }

    @usableFromInline
    struct JSONKeyedEncodingContainer<Key: CodingKey>: KeyedEncodingContainer, ~Escapable {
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
        mutating func encode<Context: ~Copyable & ~Escapable, each T>(
            with context: inout Context,
            _ props: (repeat (key: Key, value: ContainerValueEncoder<each T, Context>)),
        ) throws(EncodingError) {
            repeat try encodeElement(each props, context: &context)
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func encodeElement<Value, Context: ~Copyable & ~Escapable>(
            _ prop: (key: Key, value: ContainerValueEncoder<Value, Context>),
            context: inout Context,
        ) throws(EncodingError) {
            if isInitial {
                isInitial = false
            } else {
                session.buffer.pointee.append(._comma)
            }

            var keyWriter = JSONWriter(borrowing: session.buffer)
            keyWriter.writeString(prop.key.stringValue)
            keyWriter.writeColon()

            session.codingPath.append(.init(key: prop.key))
            defer { session.codingPath.removeLast() }

            // The element encoder shares the session, so the bytes it writes
            // are visible to the enclosing generator.
            var encoder: any Encoder & ~Copyable & ~Escapable = JSONGenerator(session: session)
            try prop.value(&encoder, with: &context)
        }
    }
#endif
