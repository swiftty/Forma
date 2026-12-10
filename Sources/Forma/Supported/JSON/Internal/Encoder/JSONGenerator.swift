#if SupportJSON
    public import struct Foundation::CGFloat
    public import struct Foundation::Data
    public import struct Foundation::Date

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
                codingPath: .init(),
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
            var writer: JSONWriter

            @usableFromInline
            var codingPath: CodingPath

            /// The encoder options; they are small and copied by value.
            @usableFromInline
            let options: UnsafePointer<JSONEncoder.Options>

            @usableFromInline
            init(
                writer: consuming JSONWriter,
                codingPath: CodingPath,
                options: UnsafePointer<JSONEncoder.Options>,
            ) {
                self.writer = writer
                self.codingPath = codingPath
                self.options = options
            }
        }
    }

    extension JSONGenerator.Session {
        @usableFromInline
        var isPrettyPrinted: Bool {
            options.pointee.outputFormatting.contains(.prettyPrinted)
        }

        @usableFromInline
        var isSortedKeys: Bool {
            options.pointee.outputFormatting.contains(.sortedKeys)
        }

        /// Converts `key` with the configured ``JSONEncoder/Options/KeyEncodingStrategy``.
        @usableFromInline
        func convertedKey(_ key: some CodingKey) -> AnyCodingKey {
            switch options.pointee.keyEncodingStrategy {
            case .useDefaultKeys:
                return AnyCodingKey(key)

            case .convertToSnakeCase:
                return AnyCodingKey(stringValue: key.stringValue.lowerSnakeCaseFromLowerCamelCase())

            case .custom(let converter):
                return AnyCodingKey(converter(codingPath.appending(.init(key: key))))
            }
        }
    }

    extension JSONGenerator {
        @usableFromInline
        mutating func encode<T>(
            _ value: borrowing T,
            with context: inout T.EncodingContext,
        ) throws(EncodingError)
        where T: Encodable & ~Copyable {
            try value.encode(to: &self, with: &context)
        }

        @usableFromInline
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
                codingPath.append(.index(index))
                defer { codingPath.removeLast() }
                try encode(value[index], with: &context)
            }
            session.writer.writeArrayEnd(hasElements: !value.isEmpty, prettyPrinted: session.isPrettyPrinted)
        }

        @usableFromInline
        mutating func encode<let size: Int, Element>(
            _ value: InlineArray<size, Element>,
            with context: inout Element.EncodingContext,
        ) throws(EncodingError)
        where Element: Encodable {
            session.writer.writeArrayBeginning()
            for index in 0..<size {
                session.writer.writeElementSeparator(initial: index == 0, prettyPrinted: session.isPrettyPrinted)
                codingPath.append(.index(index))
                defer { codingPath.removeLast() }
                try encode(value[index], with: &context)
            }
            session.writer.writeArrayEnd(hasElements: size > 0, prettyPrinted: session.isPrettyPrinted)
        }

        @usableFromInline
        mutating func encode<Key, Value>(
            _ value: [Key: Value],
            with context: inout Value.EncodingContext,
        ) throws(EncodingError)
        where Key: CodingKeyRepresentable, Value: Encodable {
            session.writer.writeObjectBeginning()
            var isInitial = true

            if session.isSortedKeys {
                for (key, element) in value.sorted(by: {
                    session.convertedKey($0.key.codingKey).stringValue
                        < session.convertedKey($1.key.codingKey).stringValue
                }) {
                    try encodeObjectEntry(
                        key: key,
                        element: element,
                        context: &context,
                        isInitial: &isInitial,
                    )
                }
            } else {
                for (key, element) in value {
                    try encodeObjectEntry(
                        key: key,
                        element: element,
                        context: &context,
                        isInitial: &isInitial,
                    )
                }
            }

            session.writer.writeObjectEnd(hasElements: !isInitial, prettyPrinted: session.isPrettyPrinted)
        }

        /// Writes one member of a JSON object.
        @usableFromInline
        mutating func encodeObjectEntry<Key: CodingKeyRepresentable, Value: Encodable>(
            key: Key,
            element: Value,
            context: inout Value.EncodingContext,
            isInitial: inout Bool,
        ) throws(EncodingError) {
            session.writer.writeElementSeparator(initial: isInitial, prettyPrinted: session.isPrettyPrinted)
            isInitial = false

            let codingKey = session.convertedKey(key.codingKey)
            session.writer.writeString(codingKey.stringValue)
            session.writer.writeColon(prettyPrinted: session.isPrettyPrinted)

            codingPath.append(.init(key: codingKey))
            defer { codingPath.removeLast() }
            try encode(element, with: &context)
        }

        @usableFromInline
        mutating func encode<Key, Value>(
            _ value: KeyValuePairs<Key, Value>,
            with context: inout Value.EncodingContext,
        ) throws(EncodingError)
        where Key: CodingKeyRepresentable, Value: Encodable {
            session.writer.writeObjectBeginning()
            var isInitial = true

            if session.isSortedKeys {
                for (key, element) in value.sorted(by: {
                    session.convertedKey($0.key.codingKey).stringValue
                        < session.convertedKey($1.key.codingKey).stringValue
                }) {
                    try encodeObjectEntry(
                        key: key,
                        element: element,
                        context: &context,
                        isInitial: &isInitial,
                    )
                }
            } else {
                for (key, element) in value {
                    try encodeObjectEntry(
                        key: key,
                        element: element,
                        context: &context,
                        isInitial: &isInitial,
                    )
                }
            }

            session.writer.writeObjectEnd(hasElements: !isInitial, prettyPrinted: session.isPrettyPrinted)
        }

        @usableFromInline
        mutating func encode(_ value: Bool) throws(EncodingError) {
            session.writer.writeBool(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int8) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int16) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int32) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int64) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int128) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt8) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt16) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt32) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt64) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt128) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Float) throws(EncodingError) {
            session.writer.writeFloatingPoint(value)
        }

        @usableFromInline
        mutating func encode(_ value: Double) throws(EncodingError) {
            session.writer.writeFloatingPoint(value)
        }

        @usableFromInline
        mutating func encode(_ value: CGFloat) throws(EncodingError) {
            session.writer.writeFloatingPoint(value)
        }

        @usableFromInline
        mutating func encode(_ value: Float16) throws(EncodingError) {
            session.writer.writeFloatingPoint(value)
        }

        @usableFromInline
        mutating func encode(_ value: String) throws(EncodingError) {
            session.writer.writeString(value)
        }

        @usableFromInline
        mutating func encodeNil() throws(EncodingError) {
            session.writer.writeNull()
        }

        /// Encodes `value` with the configured ``JSONEncoder/Options/DateEncodingStrategy``.
        @usableFromInline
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
        @usableFromInline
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
#endif
