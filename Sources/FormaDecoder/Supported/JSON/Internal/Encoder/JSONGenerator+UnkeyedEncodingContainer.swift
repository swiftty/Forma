#if SupportJSON
    extension JSONGenerator {

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func container<T: ~Copyable>(
            body: (inout AnyUnkeyedEncodingContainer) throws(EncodingError) -> T
        ) throws(EncodingError) -> T {
            let start = session.writer.count
            session.writer.writeArrayBeginning()

            var container = AnyUnkeyedEncodingContainer(
                JSONUnkeyedEncodingContainer(session: session)
            )
            let result = try body(&container)

            session.writer.writeArrayEnd(
                hasElements: session.writer.count > start + 1,
                prettyPrinted: session.isPrettyPrinted,
            )
            return result
        }
    }

    @usableFromInline
    struct JSONUnkeyedEncodingContainer: UnkeyedEncodingContainer, ~Escapable {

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
        mutating func encode<Context: ~Copyable & ~Escapable, each T>(
            with context: inout Context,
            _ props: (repeat (index: Int, value: ContainerValueEncoder<each T, Context>)),
        ) throws(EncodingError) {
            var maxIndex = -1
            repeat maxIndex = max(maxIndex, (each props).index)

            typealias ElementEncoder =
                (inout any Encoder & ~Copyable & ~Escapable, inout Context) throws(EncodingError) -> Void

            try withUnsafeTemporaryAllocation(
                of: ElementEncoder?.self,
                capacity: maxIndex + 1,
            ) { slots throws(EncodingError) in
                slots.initialize(repeating: nil)
                defer { slots.deinitialize() }

                repeat slots[(each props).index] = (each props).value.encode

                for index in 0..<slots.count {
                    session.writer.writeElementSeparator(
                        initial: isInitial,
                        prettyPrinted: session.isPrettyPrinted,
                    )
                    isInitial = false

                    session.codingPath.append(.index(index))
                    defer { session.codingPath.removeLast() }

                    // The element encoder shares the session's buffer, so the
                    // bytes it writes are visible to the enclosing generator.
                    var encoder: any Encoder & ~Copyable & ~Escapable = JSONGenerator(session: session)

                    if let elementEncoder = slots[index] {
                        try elementEncoder(&encoder, &context)
                    } else {
                        try encoder.encodeNil()
                    }
                }
            }
        }
    }
#endif
