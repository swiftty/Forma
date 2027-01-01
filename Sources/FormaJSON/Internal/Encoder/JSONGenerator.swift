public import struct Foundation::CGFloat
public import struct Foundation::Data
public import struct Foundation::Date
public import FormaCore

@usableFromInline
struct JSONGenerator: Encoder, ~Copyable, ~Escapable {
    @usableFromInline
    var session: Session

    @usableFromInline
    var codingPath: CodingPath {
        get { session.codingPath }
        set { session.codingPath = newValue }
    }

    @usableFromInline
    @_lifetime(immortal)
    init(writer: consuming JSONWriter, options: UnsafePointer<JSONEncoder.Options>) {
        self.session = Session(
            writer: writer,
            options: options,
        )
    }

    @usableFromInline
    @_lifetime(immortal)
    init(session: Session) {
        self.session = session
    }

    /// The encoded JSON as a UTF-8 string.
    @usableFromInline
    var string: String {
        session.writer.string
    }
}

extension JSONGenerator {
    /// Mutable encoding progress shared between the generator and its
    /// containers.
    ///
    /// Reference semantics are intentional: copies of the generator and of
    /// a container all observe the same coding path and output bytes.
    @usableFromInline
    final class Session {
        @usableFromInline
        let writer: JSONWriter

        /// The coding path, reached through a raw pointer.
        ///
        /// Keeping it behind a pointer avoids the dynamic exclusivity
        /// checks a class stored property pays on every mutation.
        @usableFromInline
        let codingPathStorage: UnsafeMutablePointer<CodingPath>

        @usableFromInline
        var codingPath: CodingPath {
            get { codingPathStorage.pointee }
            set { codingPathStorage.pointee = newValue }
        }

        /// The encoder options; they are small and copied by value.
        @usableFromInline
        let options: UnsafePointer<JSONEncoder.Options>

        @usableFromInline
        init(
            writer: consuming JSONWriter,
            options: UnsafePointer<JSONEncoder.Options>,
        ) {
            self.writer = writer
            self.options = options
            self.codingPathStorage = .allocate(capacity: 1)
            self.codingPathStorage.initialize(to: .init())
        }

        deinit {
            self.codingPathStorage.deinitialize(count: 1)
            self.codingPathStorage.deallocate()
        }

        /// Appends `component` to the coding path.
        @inlinable
        func appendCodingPath(_ component: CodingPath.Component) {
            codingPathStorage.pointee.append(component)
        }

        /// Removes the last coding path component.
        @inlinable
        func removeLastCodingPath() {
            codingPathStorage.pointee.removeLast()
        }
    }
}

extension JSONGenerator.Session {
    @inlinable
    var isPrettyPrinted: Bool {
        options.pointee.outputFormatting.contains(.prettyPrinted)
    }

    @inlinable
    var isSortedKeys: Bool {
        options.pointee.outputFormatting.contains(.sortedKeys)
    }

    @inlinable
    var isDefaultKeyStrategy: Bool {
        if case .useDefaultKeys = options.pointee.keyEncodingStrategy {
            return true
        }
        return false
    }

    /// Converts `key` with the configured ``JSONEncoder/Options/KeyEncodingStrategy``.
    @inlinable
    func convertedKey(_ key: some CodingKey) -> AnyCodingKey {
        switch options.pointee.keyEncodingStrategy {
        case .useDefaultKeys:
            // The string and integer representations are already known,
            // so do not parse the string looking for an integer value.
            return AnyCodingKey(stringValue: key.stringValue, intValue: key.intValue)

        case .convertToSnakeCase:
            return AnyCodingKey(stringValue: key.stringValue.lowerSnakeCaseFromLowerCamelCase())

        case .custom(let converter):
            return AnyCodingKey(converter(codingPath.appending(.init(key: key))))
        }
    }
}

extension JSONGenerator {
    /// The sort key and original index of one object entry.
    ///
    /// Sorting a concrete, non-generic array is much faster than sorting the
    /// full entries, whose element type is generic over the key and value.
    @usableFromInline
    struct SortedEntry {
        @usableFromInline
        var key: String

        @usableFromInline
        var index: Int

        @inlinable
        init(key: String, index: Int) {
            self.key = key
            self.index = index
        }
    }

    @inlinable
    mutating func encode<T>(
        _ value: borrowing T,
        with context: inout T.EncodingContext,
    ) throws(EncodingError)
    where T: Encodable & ~Copyable {
        try value.encode(to: &self, with: &context)
    }

    @inlinable
    mutating func encode<Element>(
        _ value: [Element],
        with context: inout Element.EncodingContext,
    ) throws(EncodingError)
    where Element: Encodable {
        session.writer.writeArrayBeginning()
        for index in value.indices {
            session.writer.writeElementSeparator(
                initial: index == value.startIndex,
                prettyPrinted: session.isPrettyPrinted,
            )
            session.appendCodingPath(.index(index))
            defer { session.removeLastCodingPath() }
            try encode(value[index], with: &context)
        }
        session.writer.writeArrayEnd(hasElements: !value.isEmpty, prettyPrinted: session.isPrettyPrinted)
    }

    @inlinable
    mutating func encode<let size: Int, Element>(
        _ value: InlineArray<size, Element>,
        with context: inout Element.EncodingContext,
    ) throws(EncodingError)
    where Element: Encodable {
        session.writer.writeArrayBeginning()
        for index in 0..<size {
            session.writer.writeElementSeparator(initial: index == 0, prettyPrinted: session.isPrettyPrinted)
            session.appendCodingPath(.index(index))
            defer { session.removeLastCodingPath() }
            try encode(value[index], with: &context)
        }
        session.writer.writeArrayEnd(hasElements: size > 0, prettyPrinted: session.isPrettyPrinted)
    }

    @inlinable
    mutating func encode<Key, Value>(
        _ value: [Key: Value],
        with context: inout Value.EncodingContext,
    ) throws(EncodingError)
    where Key: CodingKeyRepresentable, Value: Encodable {
        session.writer.writeObjectBeginning()
        var isInitial = true
        try encodeObjectEntries(value, context: &context, isInitial: &isInitial)
        session.writer.writeObjectEnd(hasElements: !isInitial, prettyPrinted: session.isPrettyPrinted)
    }

    /// Writes the members of a JSON object, sorted by converted key when
    /// `sortedKeys` is set.
    ///
    /// With `sortedKeys`, each key is converted exactly once, before any
    /// element is encoded. The comparator then uses the precomputed
    /// converted keys, and `encodeObjectEntry` writes the same keys, so a
    /// custom converter is never re-run for the same entry and cannot
    /// return different results for sorting and writing.
    @inlinable
    mutating func encodeObjectEntries<Key: CodingKeyRepresentable, Value: Encodable, Entries: Sequence>(
        _ entries: Entries,
        context: inout Value.EncodingContext,
        isInitial: inout Bool,
    ) throws(EncodingError)
    where Entries.Element == (key: Key, value: Value) {
        if session.isSortedKeys {
            var converted: [(key: Key, element: Value, codingKey: AnyCodingKey?)] = []
            var sortKeys: [SortedEntry] = []
            let count = entries.underestimatedCount
            converted.reserveCapacity(count)
            sortKeys.reserveCapacity(count)
            for (key, element) in entries {
                // The `String` fast path in `encodeObjectEntry` needs no
                // conversion, and its sort key is the string itself.
                let stringKey = key as? String
                let codingKey: AnyCodingKey? =
                    session.isDefaultKeyStrategy && stringKey != nil
                    ? nil
                    : session.convertedKey(key.codingKey)
                let sortKey =
                    codingKey?.stringValue ?? stringKey ?? key.codingKey.stringValue
                sortKeys.append(SortedEntry(key: sortKey, index: converted.count))
                converted.append(
                    (
                        key: key,
                        element: element,
                        codingKey: codingKey,
                    )
                )
            }
            sortKeys.sort(by: { $0.key < $1.key })
            for sortEntry in sortKeys {
                let entry = converted[sortEntry.index]
                try encodeObjectEntry(
                    key: entry.key,
                    codingKey: entry.codingKey,
                    element: entry.element,
                    context: &context,
                    isInitial: &isInitial,
                )
            }
        } else {
            for (key, element) in entries {
                try encodeObjectEntry(
                    key: key,
                    codingKey: nil,
                    element: element,
                    context: &context,
                    isInitial: &isInitial,
                )
            }
        }
    }

    /// Writes one member of a JSON object.
    ///
    /// Pass a precomputed `codingKey` when it has already been converted
    /// for sorting; `nil` converts the key here, unless the `String` fast
    /// path applies.
    @inlinable
    mutating func encodeObjectEntry<Key: CodingKeyRepresentable, Value: Encodable>(
        key: Key,
        codingKey: AnyCodingKey?,
        element: Value,
        context: inout Value.EncodingContext,
        isInitial: inout Bool,
    ) throws(EncodingError) {
        if codingKey == nil, session.isDefaultKeyStrategy, let stringKey = key as? String {
            // `String.codingKey` boxes a `_DictionaryCodingKey` in an
            // existential on every call; use the string directly.
            session.writer.writeKey(
                stringKey,
                initial: isInitial,
                prettyPrinted: session.isPrettyPrinted,
            )
            isInitial = false

            if let intValue = Int(stringKey) {
                session.appendCodingPath(.intKey(intValue))
            } else {
                session.appendCodingPath(.stringKey(stringKey))
            }
            defer { session.removeLastCodingPath() }
            try encode(element, with: &context)
            return
        }

        let codingKey = codingKey ?? session.convertedKey(key.codingKey)
        session.writer.writeKey(
            codingKey.stringValue,
            initial: isInitial,
            prettyPrinted: session.isPrettyPrinted,
        )
        isInitial = false

        session.appendCodingPath(.init(key: codingKey))
        defer { session.removeLastCodingPath() }
        try encode(element, with: &context)
    }

    @inlinable
    mutating func encode<Key, Value>(
        _ value: KeyValuePairs<Key, Value>,
        with context: inout Value.EncodingContext,
    ) throws(EncodingError)
    where Key: CodingKeyRepresentable, Value: Encodable {
        session.writer.writeObjectBeginning()
        var isInitial = true
        try encodeObjectEntries(value, context: &context, isInitial: &isInitial)
        session.writer.writeObjectEnd(hasElements: !isInitial, prettyPrinted: session.isPrettyPrinted)
    }

    @inlinable
    mutating func encode(_ value: Bool) throws(EncodingError) {
        session.writer.writeBool(value)
    }

    @inlinable
    mutating func encode(_ value: Int) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: Int8) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: Int16) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: Int32) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: Int64) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: Int128) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: UInt) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: UInt8) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: UInt16) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: UInt32) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: UInt64) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: UInt128) throws(EncodingError) {
        session.writer.writeInteger(value)
    }

    @inlinable
    mutating func encode(_ value: Float) throws(EncodingError) {
        session.writer.writeFloatingPoint(value)
    }

    @inlinable
    mutating func encode(_ value: Double) throws(EncodingError) {
        session.writer.writeFloatingPoint(value)
    }

    @inlinable
    mutating func encode(_ value: CGFloat) throws(EncodingError) {
        session.writer.writeFloatingPoint(value)
    }

    @inlinable
    mutating func encode(_ value: Float16) throws(EncodingError) {
        session.writer.writeFloatingPoint(value)
    }

    @inlinable
    mutating func encode(_ value: String) throws(EncodingError) {
        session.writer.writeString(value)
    }

    @inlinable
    mutating func encodeNil() throws(EncodingError) {
        session.writer.writeNull()
    }

    /// Encodes `value` with the configured ``JSONEncoder/Options/DateEncodingStrategy``.
    @inlinable
    mutating func encode(_ value: Date) throws(EncodingError) {
        switch session.options.pointee.dateEncodingStrategy {
        case .deferredToDate:
            session.writer.writeFloatingPoint(value.timeIntervalSinceReferenceDate)

        case .secondsSince1970:
            session.writer.writeFloatingPoint(value.timeIntervalSince1970)

        case .millisecondsSince1970:
            session.writer.writeFloatingPoint(value.timeIntervalSince1970 * 1000)

        case .iso8601:
            // Matches the style ``JSONDecoder`` uses to parse ISO 8601 dates.
            let string = value.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
            session.writer.writeString(string)

        case .formatted(let formatter):
            session.writer.writeString(formatter.string(from: value))

        case .custom(let custom):
            var encoder: any Encoder & ~Copyable & ~Escapable = JSONGenerator(session: session)
            try custom(value, &encoder)
        }
    }

    /// Encodes `value` with the configured ``JSONEncoder/Options/DataEncodingStrategy``.
    @inlinable
    mutating func encode(_ value: Data) throws(EncodingError) {
        switch session.options.pointee.dataEncodingStrategy {
        case .deferredToData:
            var context: Void = ()
            try encode([UInt8](value), with: &context)

        case .base64:
            session.writer.writeString(value.base64EncodedString())

        case .custom(let custom):
            var encoder: any Encoder & ~Copyable & ~Escapable = JSONGenerator(session: session)
            try custom(value, &encoder)
        }
    }
}
