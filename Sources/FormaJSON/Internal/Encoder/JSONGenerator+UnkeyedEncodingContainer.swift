public import FormaCore

extension JSONGenerator {

    @inlinable
    @_lifetime(copy self)
    mutating func container() throws(EncodingError) -> AnyUnkeyedEncodingContainer {
        session.writer.writeArrayBeginning()

        return AnyUnkeyedEncodingContainer(
            JSONUnkeyedEncodingContainer(session: session)
        )
    }
}

@usableFromInline
struct JSONUnkeyedEncodingContainer: UnkeyedEncodingContainer, ~Copyable, ~Escapable {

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
    var finished: Bool

    @usableFromInline
    var nextIndex: Int = 0

    @usableFromInline
    @_lifetime(immortal)
    init(session: JSONGenerator.Session) {
        self.session = session
        self.isInitial = true
        self.finished = false
    }

    @usableFromInline
    consuming func finish() throws(EncodingError) {
        // Defensive: `finish()` is consuming, but do not write the closing
        // delimiter twice if the witness is ever reached again.
        guard !finished else { return }
        finished = true
        session.writer.writeArrayEnd(
            hasElements: !isInitial,
            prettyPrinted: session.isPrettyPrinted,
        )
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func encode<Value: Encodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ value: borrowing Value,
        with context: inout Context,
    ) throws(EncodingError)
    where Value.EncodingContext == Context {
        writeElementSeparator()
        session.appendCodingPath(.index(nextIndex))
        defer { session.removeLastCodingPath() }
        nextIndex += 1

        // The element encoder shares the session's buffer, so the bytes it
        // writes are visible to the enclosing generator.
        var encoder: any Encoder & ~Copyable & ~Escapable = JSONGenerator(session: session)
        try value.encode(to: &encoder, with: &context)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func encodeNil() throws(EncodingError) {
        writeElementSeparator()
        session.appendCodingPath(.index(nextIndex))
        defer { session.removeLastCodingPath() }
        nextIndex += 1

        var encoder: any Encoder & ~Copyable & ~Escapable = JSONGenerator(session: session)
        try encoder.encodeNil()
    }

    @usableFromInline
    @_lifetime(self: copy self)
    mutating func writeElementSeparator() {
        precondition(!finished, "Cannot encode into a finished container.")
        session.writer.writeElementSeparator(
            initial: isInitial,
            prettyPrinted: session.isPrettyPrinted,
        )
        isInitial = false
    }
}
