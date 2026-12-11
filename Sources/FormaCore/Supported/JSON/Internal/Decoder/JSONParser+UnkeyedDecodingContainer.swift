#if SupportJSON
    import Foundation

    extension JSONParser {
        @usableFromInline
        @_lifetime(self: copy self)
        package mutating func container<T: ~Copyable>(
            body: (inout AnyUnkeyedDecodingContainer) throws(DecodingError) -> T
        ) throws(DecodingError) -> T {
            try state.reader.parseArrayBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            var container = AnyUnkeyedDecodingContainer(
                JSONUnkeyedContainer(state: state, session: session)
            )
            // See `decode(keyedBy:body:)`: the shared `session` holds all progress,
            // so only the cursor has to be brought back to this parser.
            defer { self.state.reader.cursor = session.cursor }
            return try body(&container)
        }
    }

    // MARK: - specialized forwarding

    // See `AnyKeyedDecodingContainer` for the rationale. Calling the requirement
    // through the existential removes generic specialization from the pack based
    // loop, which is significantly slower. This overload is statically resolved for
    // the type-erased wrapper and re-enters the concrete JSON implementation.
    extension AnyUnkeyedDecodingContainer {

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        public mutating func decode<each T, U: ~Copyable>(
            to body: (repeat each T) -> U,
            _ props: (repeat (index: Int, value: ContainerValueDecoder<each T, Void>)),
        ) throws(DecodingError) -> U {
            guard var jsonContainer = inner as? JSONUnkeyedContainer else {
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
            _ props: (repeat (index: Int, value: ContainerValueDecoder<each T, Void>)),
        ) throws(DecodingError) -> U {
            guard var jsonContainer = inner as? JSONUnkeyedContainer else {
                return try inner.decode(with: &context, to: body, (repeat each props))
            }

            return try jsonContainer.decode(with: &context, to: body, (repeat each props))
        }
    }

    @usableFromInline
    struct JSONUnkeyedContainer: UnkeyedDecodingContainer, ~Escapable {
        @usableFromInline
        var codingPath: CodingPath {
            session.codingPath
        }

        @usableFromInline
        var bytes: UnsafeRawBufferPointer

        @usableFromInline
        var session: JSONParser.Session

        @usableFromInline
        @_lifetime(copy state)
        init(state: consuming JSONParser.ParsingState, session: consuming JSONParser.Session) {
            self.bytes = state.reader.source.bytes
            self.session = session
            self.session.cursor = state.reader.cursor
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode<each T, U: ~Copyable>(
            to body: (repeat each T) -> U,
            _ props: (repeat (index: Int, value: ContainerValueDecoder<each T, Void>)),
        ) throws(DecodingError) -> U {
            var context: Void = ()
            return try decode(with: &context, to: body, (repeat each props))
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
            with context: inout Context,
            to body: (repeat each T) -> U,
            _ props: (repeat (index: Int, value: ContainerValueDecoder<each T, Context>)),
        ) throws(DecodingError) -> U {
            // `self` is ~Escapable, so the shared session is copied into a local
            // before the nested functions below capture it.
            let session = self.session
            var state = JSONParser.ParsingState(bytes: bytes, session: session)
            defer { session.cursor = state.reader.cursor }

            var propertyCount = 0
            repeat propertyCount += _packElementCount((each props).index)

            return try withUnsafeTemporaryAllocation(
                of: Any?.self, capacity: propertyCount,
            ) { results throws(DecodingError) -> U in

                results.initialize(repeating: nil)
                defer { results.deinitialize() }

                var isInitial = true
                var index = 0

                while try state.reader.expectArrayInfix(initial: isInitial)
                    >> .dataCorrupted(codingPath: session.codingPath)
                {
                    defer { isInitial = false }

                    session.push(.index(index))
                    defer { session.pop() }
                    defer { index += 1 }

                    var position: Int?
                    var matchIndex = 0
                    repeat _updateMatch((each props).index, target: index, position: &position, counter: &matchIndex)

                    guard let position else {
                        try state.reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
                        continue
                    }

                    var valueParser = JSONParser(state: state, session: session)
                    var propertyIndex = 0
                    repeat try _decodePackValue(
                        (each props).value,
                        at: position,
                        into: results,
                        counter: &propertyIndex,
                        parser: &valueParser,
                        context: &context,
                    )
                    state = valueParser.state
                }

                func cast<Ti>(
                    _ typeIndex: Int,
                    _ position: inout Int,
                    _ state: borrowing JSONParser.ParsingState,
                ) throws(DecodingError) -> Ti {
                    let stored = results[position]
                    position += 1
                    if stored == nil, Ti.self == Void.self {
                        return () as! Ti
                    }
                    guard let value = stored as? Ti else {
                        var codingPath = session.codingPath
                        codingPath.append(.index(typeIndex))
                        throw .dataCorrupted(
                            .init(
                                codingPath: codingPath,
                                debugDescription: "Expected a value at index \(typeIndex), but the array ended early.",
                                location: state.reader.location(),
                            )
                        )
                    }
                    return value
                }

                var castPosition = 0
                return try body(repeat cast((each props).index, &castPosition, state))
            }
        }
    }

    /// Records the pack position of the property with the given index.
    @inlinable
    @inline(always)
    func _updateMatch(_ propertyIndex: Int, target: Int, position: inout Int?, counter: inout Int) {
        if position == nil, propertyIndex == target {
            position = counter
        }
        counter += 1
    }

    /// Decodes one pack element into its scratch slot when it is the requested one.
    @inlinable
    @inline(always)
    func _decodePackValue<Value, Context: ~Copyable & ~Escapable>(
        _ decoder: ContainerValueDecoder<Value, Context>,
        at position: Int,
        into results: UnsafeMutableBufferPointer<Any?>,
        counter: inout Int,
        parser: inout JSONParser,
        context: inout Context,
    ) throws(DecodingError) {
        if counter == position {
            results[counter] = try decoder(&parser, with: &context) as Any
        }
        counter += 1
    }
#endif
