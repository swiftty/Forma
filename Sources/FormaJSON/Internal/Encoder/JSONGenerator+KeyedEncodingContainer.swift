public import FormaCore

extension JSONGenerator {

    @inlinable
    @_lifetime(copy self)
    mutating func container<Key: CodingKey>(
        keyedBy type: Key.Type
    ) throws(EncodingError) -> AnyKeyedEncodingContainer<Key> {
        session.writer.writeObjectBeginning()

        return AnyKeyedEncodingContainer(
            JSONKeyedEncodingContainer<Key>(session: session)
        )
    }
}

@usableFromInline
struct JSONKeyedEncodingContainer<Key: CodingKey>: KeyedEncodingContainer, ~Copyable, ~Escapable {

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

    /// One value encoded while `sortedKeys` is set, holding ownership of the
    /// raw bytes until `finish()` or deinitialization frees them.
    @usableFromInline
    struct PendingEntry {
        @usableFromInline
        var key: Key

        @usableFromInline
        var storage: UnsafeMutableRawPointer

        @usableFromInline
        var count: Int
    }

    /// Values encoded while `sortedKeys` is set, held as raw bytes until
    /// `finish()` writes them in sorted key order.
    @usableFromInline
    var pending: [PendingEntry] = []

    @usableFromInline
    @_lifetime(immortal)
    init(session: JSONGenerator.Session) {
        self.session = session
        self.isInitial = true
        self.finished = false
    }

    deinit {
        for entry in pending {
            entry.storage.deallocate()
        }
    }

    @usableFromInline
    consuming func finish() throws(EncodingError) {
        // Defensive: `finish()` is consuming, but do not write the closing
        // delimiter twice if the witness is ever reached again.
        guard !finished else { return }
        if session.isSortedKeys {
            // Convert each key exactly once: sorting and writing must use
            // the same converted keys, so a custom converter is never
            // re-run for the same entry.
            var convertedKeys: [AnyCodingKey] = []
            var sortKeys: [JSONGenerator.SortedEntry] = []
            convertedKeys.reserveCapacity(pending.count)
            sortKeys.reserveCapacity(pending.count)
            for index in pending.indices {
                let codingKey = session.convertedKey(pending[index].key)
                convertedKeys.append(codingKey)
                sortKeys.append(JSONGenerator.SortedEntry(key: codingKey.stringValue, index: index))
            }
            sortKeys.sort(by: { $0.key < $1.key })
            for sortEntry in sortKeys {
                let entry = pending[sortEntry.index]
                try writeRawElement(
                    codingKey: convertedKeys[sortEntry.index],
                    base: entry.storage,
                    count: entry.count,
                )
            }
            for entry in pending {
                entry.storage.deallocate()
            }
            pending.removeAll()
        }
        finished = true
        session.writer.writeObjectEnd(
            hasElements: !isInitial,
            prettyPrinted: session.isPrettyPrinted,
        )
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func encode<Value: Encodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ value: borrowing Value,
        forKey key: Key,
        with context: inout Context,
    ) throws(EncodingError)
    where Value.EncodingContext == Context {
        precondition(!finished, "Cannot encode into a finished container.")
        if session.isSortedKeys {
            try encodeSortedValue(value, forKey: key, with: &context)
        } else {
            try writeElement(
                key: key,
                encode: { encoder, context throws(EncodingError) in
                    try value.encode(to: &encoder, with: &context)
                },
                context: &context,
            )
        }
    }

    /// Encodes `value` into a temporary buffer so it can be written in
    /// sorted key order at `finish()`.
    @usableFromInline
    @inline(never)
    mutating func encodeSortedValue<Value: Encodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ value: borrowing Value,
        forKey key: Key,
        with context: inout Context,
    ) throws(EncodingError)
    where Value.EncodingContext == Context {
        var buffer = JSONBuffer()
        // Seed the depth so nested containers indent as they would in the
        // enclosing object.
        buffer.depth = session.writer.buffer.pointee.depth
        try withUnsafeMutablePointer(to: &buffer) { pointer throws(EncodingError) in
            var generator = JSONGenerator(writer: JSONWriter(borrowing: pointer), options: session.options)
            try value.encode(to: &generator, with: &context)
        }
        let (storage, count) = buffer.takeStorage()
        pending.append(
            PendingEntry(
                key: key,
                storage: storage,
                count: count,
            )
        )
    }

    /// Writes a precomputed key and its previously encoded raw bytes.
    @usableFromInline
    @_lifetime(self: copy self)
    mutating func writeRawElement(
        codingKey: AnyCodingKey,
        base: UnsafeMutableRawPointer,
        count: Int,
    ) throws(EncodingError) {
        precondition(!finished, "Cannot encode into a finished container.")
        session.writer.writeKey(
            codingKey.stringValue,
            initial: isInitial,
            prettyPrinted: session.isPrettyPrinted,
        )
        isInitial = false

        session.appendCodingPath(.init(key: codingKey))
        defer { session.removeLastCodingPath() }

        session.writer.appendBytes(
            base.assumingMemoryBound(to: UInt8.self),
            byteCount: count,
        )
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func writeElement<Context: ~Copyable & ~Escapable>(
        key: Key,
        encode: (inout any Encoder & ~Copyable & ~Escapable, inout Context) throws(EncodingError) -> Void,
        context: inout Context,
    ) throws(EncodingError) {
        precondition(!finished, "Cannot encode into a finished container.")
        let codingKey = session.convertedKey(key)
        session.writer.writeKey(
            codingKey.stringValue,
            initial: isInitial,
            prettyPrinted: session.isPrettyPrinted,
        )
        isInitial = false

        session.appendCodingPath(.init(key: codingKey))
        defer { session.removeLastCodingPath() }

        // The element encoder shares the session, so the bytes it writes
        // are visible to the enclosing generator.
        var encoder: any Encoder & ~Copyable & ~Escapable = JSONGenerator(session: session)
        try encode(&encoder, &context)
    }
}
