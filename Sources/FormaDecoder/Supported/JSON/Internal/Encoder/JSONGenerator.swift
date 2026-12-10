#if SupportJSON
    public import struct Foundation::CGFloat
    public import struct Foundation::Data
    public import struct Foundation::Date

    @usableFromInline
    struct JSONGenerator: Encoder, ~Copyable, ~Escapable {
        @usableFromInline
        var writer: JSONWriter

        @usableFromInline
        var session: Session

        @usableFromInline
        var codingPath: CodingPath {
            get { session.codingPath }
            set { session.codingPath = newValue }
        }

        @usableFromInline
        @_lifetime(copy writer)
        init(writer: consuming JSONWriter) {
            self.writer = writer
            self.session = Session(
                codingPath: .init(),
                buffer: self.writer.buffer,
            )
        }

        @usableFromInline
        @_lifetime(immortal)
        init(session: Session) {
            self.writer = JSONWriter(borrowing: session.buffer)
            self.session = session
        }

        /// The encoded JSON as a UTF-8 string.
        @usableFromInline
        var string: String {
            writer.string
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
            var codingPath: CodingPath

            @usableFromInline
            let buffer: UnsafeMutablePointer<JSONBuffer>

            @usableFromInline
            init(codingPath: CodingPath, buffer: UnsafeMutablePointer<JSONBuffer>) {
                self.codingPath = codingPath
                self.buffer = buffer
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
            writer.writeArrayBeginning()
            for index in value.indices {
                if index != value.startIndex {
                    writer.writeComma()
                }
                codingPath.append(.index(index))
                defer { codingPath.removeLast() }
                try encode(value[index], with: &context)
            }
            writer.writeArrayEnd()
        }

        @usableFromInline
        mutating func encode<let size: Int, Element>(
            _ value: InlineArray<size, Element>,
            with context: inout Element.EncodingContext,
        ) throws(EncodingError)
        where Element: Encodable {
            writer.writeArrayBeginning()
            for index in 0..<size {
                if index > 0 {
                    writer.writeComma()
                }
                codingPath.append(.index(index))
                defer { codingPath.removeLast() }
                try encode(value[index], with: &context)
            }
            writer.writeArrayEnd()
        }

        @usableFromInline
        mutating func encode<Key, Value>(
            _ value: [Key: Value],
            with context: inout Value.EncodingContext,
        ) throws(EncodingError)
        where Key: CodingKeyRepresentable, Value: Encodable {
            writer.writeObjectBeginning()
            var isInitial = true
            for (key, element) in value {
                if isInitial {
                    isInitial = false
                } else {
                    writer.writeComma()
                }

                let codingKey = key.codingKey
                writer.writeString(codingKey.stringValue)
                writer.writeColon()

                codingPath.append(.init(key: codingKey))
                defer { codingPath.removeLast() }
                try encode(element, with: &context)
            }
            writer.writeObjectEnd()
        }

        @usableFromInline
        mutating func encode<Key, Value>(
            _ value: KeyValuePairs<Key, Value>,
            with context: inout Value.EncodingContext,
        ) throws(EncodingError)
        where Key: CodingKeyRepresentable, Value: Encodable {
            writer.writeObjectBeginning()
            var isInitial = true
            for (key, element) in value {
                if isInitial {
                    isInitial = false
                } else {
                    writer.writeComma()
                }

                let codingKey = key.codingKey
                writer.writeString(codingKey.stringValue)
                writer.writeColon()

                codingPath.append(.init(key: codingKey))
                defer { codingPath.removeLast() }
                try encode(element, with: &context)
            }
            writer.writeObjectEnd()
        }

        @usableFromInline
        mutating func encode(_ value: Bool) throws(EncodingError) {
            writer.writeBool(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int8) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int16) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int32) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int64) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Int128) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt8) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt16) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt32) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt64) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: UInt128) throws(EncodingError) {
            writer.writeInteger(value)
        }

        @usableFromInline
        mutating func encode(_ value: Float) throws(EncodingError) {
            writer.writeFloatingPoint(value)
        }

        @usableFromInline
        mutating func encode(_ value: Double) throws(EncodingError) {
            writer.writeFloatingPoint(value)
        }

        @usableFromInline
        mutating func encode(_ value: CGFloat) throws(EncodingError) {
            writer.writeFloatingPoint(value)
        }

        @usableFromInline
        mutating func encode(_ value: Float16) throws(EncodingError) {
            writer.writeFloatingPoint(value)
        }

        @usableFromInline
        mutating func encode(_ value: String) throws(EncodingError) {
            writer.writeString(value)
        }

        @usableFromInline
        mutating func encodeNil() throws(EncodingError) {
            writer.writeNull()
        }

        /// Encodes `value` as seconds since the reference date, matching the
        /// default ``JSONDecoder`` date strategy.
        @usableFromInline
        mutating func encode(_ value: Date) throws(EncodingError) {
            writer.writeFloatingPoint(value.timeIntervalSinceReferenceDate)
        }

        /// Encodes `value` as a Base64 string, matching the default ``JSONDecoder``
        /// data strategy.
        @usableFromInline
        mutating func encode(_ value: Data) throws(EncodingError) {
            writer.writeString(value.base64EncodedString())
        }
    }
#endif
