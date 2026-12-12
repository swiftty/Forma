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
            @usableFromInline
            @inlinable
            func appendCodingPath(_ component: CodingPath.Component) {
                codingPathStorage.pointee.append(component)
            }

            /// Removes the last coding path component.
            @usableFromInline
            @inlinable
            func removeLastCodingPath() {
                codingPathStorage.pointee.removeLast()
            }
        }
    }

    extension JSONGenerator.Session {
        @usableFromInline
        @inlinable
        var isPrettyPrinted: Bool {
            options.pointee.outputFormatting.contains(.prettyPrinted)
        }

        @usableFromInline
        @inlinable
        var isSortedKeys: Bool {
            options.pointee.outputFormatting.contains(.sortedKeys)
        }

        @usableFromInline
        @inlinable
        var isDefaultKeyStrategy: Bool {
            if case .useDefaultKeys = options.pointee.keyEncodingStrategy {
                return true
            }
            return false
        }

        /// Converts `key` with the configured ``JSONEncoder/Options/KeyEncodingStrategy``.
        @usableFromInline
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
        @usableFromInline
        @inlinable
        mutating func encode<T>(
            _ value: borrowing T,
            with context: inout T.EncodingContext,
        ) throws(EncodingError)
        where T: Encodable & ~Copyable {
            try value.encode(to: &self, with: &context)
        }

        @usableFromInline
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

        @usableFromInline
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

        @usableFromInline
        @inlinable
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
        @inlinable
        mutating func encodeObjectEntry<Key: CodingKeyRepresentable, Value: Encodable>(
            key: Key,
            element: Value,
            context: inout Value.EncodingContext,
            isInitial: inout Bool,
        ) throws(EncodingError) {
            if session.isDefaultKeyStrategy, let stringKey = key as? String {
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

            let codingKey = session.convertedKey(key.codingKey)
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

        @usableFromInline
        @inlinable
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
        @inlinable
        mutating func encode(_ value: Bool) throws(EncodingError) {
            session.writer.writeBool(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: Int) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: Int8) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: Int16) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: Int32) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: Int64) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: Int128) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: UInt) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: UInt8) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: UInt16) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: UInt32) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: UInt64) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: UInt128) throws(EncodingError) {
            session.writer.writeInteger(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: Float) throws(EncodingError) {
            session.writer.writeFloatingPoint(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: Double) throws(EncodingError) {
            session.writer.writeFloatingPoint(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: CGFloat) throws(EncodingError) {
            session.writer.writeFloatingPoint(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: Float16) throws(EncodingError) {
            session.writer.writeFloatingPoint(value)
        }

        @usableFromInline
        @inlinable
        mutating func encode(_ value: String) throws(EncodingError) {
            session.writer.writeString(value)
        }

        @usableFromInline
        @inlinable
        mutating func encodeNil() throws(EncodingError) {
            session.writer.writeNull()
        }

        /// Encodes `value` with the configured ``JSONEncoder/Options/DateEncodingStrategy``.
        @usableFromInline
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
        @usableFromInline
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
#endif
