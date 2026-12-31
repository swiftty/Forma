#if SupportJSON
    public import struct Foundation::CGFloat
    public import FormaCore

    @usableFromInline
    package struct JSONParser: Decoder, ~Escapable {
        @usableFromInline
        package var codingPath: CodingPath {
            session.codingPath
        }

        /// The mutable decoding progress shared with the type-erased containers.
        ///
        /// The container wrappers are stored in an existential whose inline buffer
        /// is three words. Everything that changes while decoding lives here, so
        /// the parser is a single reference and is stored inline instead of being
        /// boxed.
        @usableFromInline
        var session: Session

        @usableFromInline
        var reader: JSONReader {
            get { session.reader.pointee }
            set { session.reader.pointee = newValue }
        }

        @usableFromInline
        @_lifetime(immortal)
        init(reader: UnsafeMutablePointer<JSONReader>, options: UnsafePointer<JSONDecoder.Options>) {
            self.session = Session(
                reader: reader,
                depth: 0,
                codingPath: .init(),
                options: options,
            )
        }

        @usableFromInline
        @_lifetime(immortal)
        init(session: Session) {
            self.session = session
        }
    }

    extension JSONParser {
        /// Mutable decoding progress shared between the parser and its containers.
        ///
        /// Reference semantics are intentional: copies of the parser and of a
        /// container all observe the same cursor, depth and coding path.
        @usableFromInline
        final class Session {
            /// Pointer to the reader shared by every copy of the parser.
            ///
            /// The storage is owned by the caller, so mutating the reader
            /// through the pointer is visible everywhere without copying the
            /// whole value back and forth.
            @usableFromInline
            let reader: UnsafeMutablePointer<JSONReader>

            @usableFromInline
            var cursor: Cursor {
                get { reader.pointee.cursor }
                set { reader.pointee.cursor = newValue }
            }

            @usableFromInline
            var depth: Int

            /// The coding path stack.
            ///
            /// A component is pushed and popped for every decoded key and array
            /// element, so the stack lives behind a pointer: mutating it through
            /// the pointer skips the dynamic exclusivity checks (and the array
            /// retain/release traffic) of a class stored property.
            @usableFromInline
            let codingPathStorage: UnsafeMutablePointer<CodingPath>

            @usableFromInline
            var codingPath: CodingPath {
                @inline(always) get { codingPathStorage.pointee }
                @inline(always) set { codingPathStorage.pointee = newValue }
            }

            @usableFromInline
            var isKnownUTF8: Bool {
                reader.pointee.source.isKnownUTF8
            }

            @usableFromInline
            var options: UnsafePointer<JSONDecoder.Options>

            /// The worklist of deferred decodes shared by every nested parser,
            /// created on first use.
            @usableFromInline
            var deferredDriver: DeferredDriver?

            @usableFromInline
            init(
                reader: UnsafeMutablePointer<JSONReader>,
                depth: Int,
                codingPath: CodingPath,
                options: UnsafePointer<JSONDecoder.Options>,
            ) {
                self.reader = reader
                self.depth = depth
                self.codingPathStorage = .allocate(capacity: 1)
                self.codingPathStorage.initialize(to: codingPath)
                self.options = options
            }

            deinit {
                codingPathStorage.deinitialize(count: 1)
                codingPathStorage.deallocate()
            }

            @inlinable
            @inline(always)
            func push(_ component: CodingPath.Component) {
                codingPathStorage.pointee.components.append(component)
            }

            @inlinable
            @inline(always)
            func pop() {
                codingPathStorage.pointee.components.removeLast()
            }
        }
    }

    package extension JSONParser {
        @inlinable
        @_lifetime(self: copy self)
        mutating func decode<T>(_ type: T.Type, with context: inout T.DecodingContext) throws(DecodingError) -> T
        where T: Decodable, T: ~Copyable {
            try T.init(from: &self, context: &context)
        }

        @inlinable
        @_lifetime(self: copy self)
        mutating func decode<Element>(
            _ type: [Element].Type,
            with context: inout Element.DecodingContext,
        ) throws(DecodingError) -> [Element]
        where Element: Decodable {
            try reader.parseArrayBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            guard try reader.expectArrayInfix(initial: true) >> .dataCorrupted(codingPath: session.codingPath)
            else {
                return []
            }

            var result: [Element] = []

            repeat {
                session.push(.index(result.count))
                defer { session.pop() }

                let value = try decode(Element.self, with: &context)
                result.append(value)
            } while try reader.expectArrayInfix(initial: false) >> .dataCorrupted(codingPath: session.codingPath)

            return result
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode<let size: Int, Element>(
            _ type: InlineArray<size, Element>.Type,
            with context: inout Element.DecodingContext,
        ) throws(DecodingError) -> InlineArray<size, Element>
        where Element: Decodable {
            try reader.parseArrayBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            let result = try InlineArray<size, Element>({ (index: Int) throws(DecodingError) -> Element in
                session.push(.index(index))
                defer { session.pop() }

                guard
                    try reader.expectArrayInfix(initial: index == 0)
                        >> .dataCorrupted(codingPath: session.codingPath)
                else {
                    throw .dataCorrupted(
                        .init(
                            codingPath: session.codingPath,
                            debugDescription: "Expected \(size) elements for \(type), but the array ended early.",
                            location: reader.location(),
                        )
                    )
                }

                return try decode(Element.self, with: &context)
            })

            guard
                try reader.expectArrayInfix(initial: result.isEmpty)
                    >> .dataCorrupted(codingPath: session.codingPath)
            else {
                return result
            }

            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "Expected \(size) elements for \(type), but the array contains more.",
                    location: reader.location(),
                )
            )
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode<Key, Value>(
            _ type: [Key: Value].Type,
            with context: inout Value.DecodingContext,
        ) throws(DecodingError) -> [Key: Value]
        where Key: CodingKeyRepresentable, Value: Decodable {
            try decodeDictionary(Key.self, with: &context)
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decodeDictionary<Key, Value>(
            _ keyType: Key.Type,
            with context: inout Value.DecodingContext,
        ) throws(DecodingError) -> [Key: Value]
        where Key: CodingKeyRepresentable, Value: Decodable {
            if Key.self == String.self {
                switch session.options.pointee.keyDecodingStrategy {
                case .useDefaultKeys:
                    if Value.self == Int.self {
                        let result = try decodeStringKeyedIntDictionary(convertSnakeCase: false)
                        return unsafeBitCast(result, to: [Key: Value].self)
                    }
                    let result = try decodeStringKeyedDictionary(Value.self, with: &context)
                    return unsafeBitCast(result, to: [Key: Value].self)

                case .convertFromSnakeCase:
                    if Value.self == Int.self {
                        let result = try decodeStringKeyedIntDictionary(convertSnakeCase: true)
                        return unsafeBitCast(result, to: [Key: Value].self)
                    }
                    let result = try decodeStringKeyedDictionary(
                        Value.self, convertSnakeCase: true, with: &context,
                    )
                    return unsafeBitCast(result, to: [Key: Value].self)

                case .custom:
                    break
                }
            }

            return try decodeDictionarySlow(keyType, with: &context)
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decodeDictionarySlow<Key, Value>(
            _ keyType: Key.Type,
            with context: inout Value.DecodingContext,
        ) throws(DecodingError) -> [Key: Value]
        where Key: CodingKeyRepresentable, Value: Decodable {
            // The generic loop runs without specialization, so common concrete
            // shapes get a fully specialized path.
            let session = self.session
            var reader = session.reader.pointee
            try reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            var elements: [(Key, Value)] = []
            guard
                try reader.expectDictionaryInfix(initial: true) >> .dataCorrupted(codingPath: session.codingPath)
            else {
                session.reader.pointee = reader
                return [:]
            }

            let keyDecodingStrategy = session.options.pointee.keyDecodingStrategy

            repeat {
                let stringKey =
                    try reader.parseStringOrIdentifierValue()
                    >> .typeMismatch(expectedType: String.self, codingPath: session.codingPath)

                let hintKey: AnyCodingKey
                switch keyDecodingStrategy {
                case .useDefaultKeys:
                    hintKey = AnyCodingKey(stringValue: stringKey)

                case .convertFromSnakeCase:
                    hintKey = AnyCodingKey(stringValue: stringKey.lowerCamelCaseFromSnakeCase())

                case .custom(let converter):
                    // Only custom strategies observe the coding path, so avoid
                    // building a new path for the common strategies.
                    hintKey = AnyCodingKey(converter(session.codingPath.appending(.stringKey(stringKey))))
                }

                session.push(.init(key: hintKey))
                defer { session.pop() }

                guard let key = Key(codingKey: hintKey) else {
                    throw .dataCorrupted(
                        .init(
                            codingPath: session.codingPath,
                            debugDescription: "Invalid dictionary key: \(String(reflecting: stringKey))",
                            location: reader.location(),
                        )
                    )
                }

                try reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: session.codingPath)

                session.reader.pointee = reader
                let value = try decode(Value.self, with: &context)
                reader = session.reader.pointee
                elements.append((key, value))
            } while try reader.expectDictionaryInfix(initial: false)
                >> .dataCorrupted(codingPath: session.codingPath)

            session.reader.pointee = reader
            return Dictionary(elements, uniquingKeysWith: { $1 })
        }

        /// Specialized `[String: Int]` path: keys are decoded straight into a
        /// stack buffer and values are parsed without an existential decode or
        /// an intermediate tuple array.
        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decodeStringKeyedIntDictionary(
            convertSnakeCase: Bool,
        ) throws(DecodingError) -> [String: Int] {
            let session = self.session
            let documentStart = session.reader.pointee.cursor
            var reader = session.reader.pointee
            do {
                try reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)
            } catch {
                session.reader.pointee = reader
                throw error
            }

            var result: [String: Int] = [:]
            if reader.source.bytes.count > 1024 {
                result.reserveCapacity(min(reader.source.bytes.count / 8, 8192))
            }

            let rawKeyCapacity = 256
            return try withUnsafeTemporaryAllocation(byteCount: rawKeyCapacity, alignment: 1) {
                storage throws(DecodingError) -> [String: Int] in
                let keyBuffer = UnsafeMutableRawBufferPointer(
                    start: storage.baseAddress, count: rawKeyCapacity,
                )

                guard
                    try reader.expectDictionaryInfix(initial: true)
                        >> .dataCorrupted(codingPath: session.codingPath)
                else {
                    session.reader.pointee = reader
                    return [:]
                }

                var context: Void = ()
                while true {
                    guard let keyCount = reader.parseKeyBytes(into: keyBuffer) else {
                        reader.cursor = documentStart
                        session.reader.pointee = reader
                        return try decodeDictionarySlow(String.self, with: &context)
                    }

                    let finalCount =
                        convertSnakeCase
                        ? lowerCamelCaseBytes(in: keyBuffer, count: keyCount)
                        : keyCount
                    guard let finalCount else {
                        reader.cursor = documentStart
                        session.reader.pointee = reader
                        return try decodeDictionarySlow(String.self, with: &context)
                    }

                    let key = String(
                        decoding: UnsafeRawBufferPointer(rebasing: keyBuffer[0..<finalCount]),
                        as: UTF8.self,
                    )

                    try reader.expectDictionaryKeySeparator()
                        >> .dataCorrupted(codingPath: session.codingPath)

                    let valueStart = reader.cursor
                    _ = try reader.consumeWhitespaceAndPeek()
                        >> .dataCorrupted(codingPath: session.codingPath)
                    if let value = reader.parseFastIntValue() ?? reader.parseFastHexIntValue() {
                        result[key] = value
                    } else {
                        reader.cursor = valueStart
                        session.push(.stringKey(key))
                        defer { session.pop() }
                        session.reader.pointee = reader
                        let value = try decode(Int.self, with: &context)
                        reader = session.reader.pointee
                        result[key] = value
                    }

                    guard
                        try reader.expectDictionaryInfix(initial: false)
                            >> .dataCorrupted(codingPath: session.codingPath)
                    else { break }
                }

                session.reader.pointee = reader
                return result
            }
        }

        @usableFromInline
        @_lifetime(self: copy self)
        @_specialize(where Value == Int)
        @_specialize(where Value == String)
        mutating func decodeStringKeyedDictionary<Value: Decodable>(
            _ valueType: Value.Type,
            convertSnakeCase: Bool = false,
            with context: inout Value.DecodingContext,
        ) throws(DecodingError) -> [String: Value] {
            let session = self.session
            let documentStart = session.reader.pointee.cursor
            var reader = session.reader.pointee
            try reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            var result: [String: Value] = [:]
            if reader.source.bytes.count > 1024 {
                result.reserveCapacity(min(reader.source.bytes.count / 8, 8192))
            }

            let rawKeyCapacity = 256
            return try withUnsafeTemporaryAllocation(byteCount: rawKeyCapacity, alignment: 1) {
                storage throws(DecodingError) -> [String: Value] in
                let keyBuffer = UnsafeMutableRawBufferPointer(
                    start: storage.baseAddress, count: rawKeyCapacity,
                )

                guard
                    try reader.expectDictionaryInfix(initial: true)
                        >> .dataCorrupted(codingPath: session.codingPath)
                else {
                    session.reader.pointee = reader
                    return [:]
                }

                repeat {
                    let key: String
                    if let count = reader.parseKeyBytes(into: keyBuffer),
                        let finalCount =
                            convertSnakeCase
                            ? lowerCamelCaseBytes(in: keyBuffer, count: count)
                            : count
                    {
                        key = String(
                            decoding: UnsafeRawBufferPointer(rebasing: keyBuffer[0..<finalCount]),
                            as: UTF8.self,
                        )
                    } else {
                        reader.cursor = documentStart
                        session.reader.pointee = reader
                        return try decodeDictionarySlow(String.self, with: &context)
                    }

                    try reader.expectDictionaryKeySeparator()
                        >> .dataCorrupted(codingPath: session.codingPath)

                    session.push(.stringKey(key))
                    defer { session.pop() }
                    session.reader.pointee = reader
                    let value = try decode(Value.self, with: &context)
                    reader = session.reader.pointee
                    result[key] = value
                } while try reader.expectDictionaryInfix(initial: false)
                    >> .dataCorrupted(codingPath: session.codingPath)

                session.reader.pointee = reader
                return result
            }
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode<Key, Value>(
            _ type: KeyValuePairs<Key, Value>.Type,
            with context: inout Value.DecodingContext,
        ) throws(DecodingError) -> KeyValuePairs<Key, Value>
        where Key: CodingKeyRepresentable, Value: Decodable {
            func asKeyValuePairs(_ array: [(Key, Value)]) -> KeyValuePairs<Key, Value> {
                let f = unsafeBitCast(
                    KeyValuePairs<Key, Value>.init(dictionaryLiteral:)
                        as ((Key, Value)...) -> KeyValuePairs<Key, Value>,
                    to: (([(Key, Value)]) -> KeyValuePairs<Key, Value>).self,
                )

                return f(array)
            }

            try reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            guard
                try reader.expectDictionaryInfix(initial: true) >> .dataCorrupted(codingPath: session.codingPath)
            else {
                return [:]
            }

            let keyDecodingStrategy = session.options.pointee.keyDecodingStrategy
            var result: [(Key, Value)] = []

            repeat {
                let stringKey =
                    try reader.parseStringOrIdentifierValue()
                    >> .typeMismatch(expectedType: String.self, codingPath: session.codingPath)

                let hintKey: AnyCodingKey
                switch keyDecodingStrategy {
                case .useDefaultKeys:
                    hintKey = AnyCodingKey(stringValue: stringKey)

                case .convertFromSnakeCase:
                    hintKey = AnyCodingKey(stringValue: stringKey.lowerCamelCaseFromSnakeCase())

                case .custom(let converter):
                    // Only custom strategies observe the coding path, so avoid
                    // building a new path for the common strategies.
                    hintKey = AnyCodingKey(converter(session.codingPath.appending(.stringKey(stringKey))))
                }

                session.push(.init(key: hintKey))
                defer { session.pop() }

                guard let key = Key(codingKey: hintKey) else {
                    throw .dataCorrupted(
                        .init(
                            codingPath: session.codingPath,
                            debugDescription: "Invalid dictionary key: \(String(reflecting: stringKey))",
                            location: reader.location(),
                        )
                    )
                }

                try reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: session.codingPath)

                let value = try decode(Value.self, with: &context)
                result.append((key, value))
            } while try reader.expectDictionaryInfix(initial: false)
                >> .dataCorrupted(codingPath: session.codingPath)

            return asKeyValuePairs(result)
        }
    }

    package extension JSONParser {
        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode(_: Bool.Type) throws(DecodingError) -> Bool {
            _ = try reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: session.codingPath)
            return try reader.parseBool()
                >> .typeMismatch(expectedType: Bool.self, codingPath: session.codingPath)
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode(_: String.Type) throws(DecodingError) -> String {
            _ = try reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: session.codingPath)
            return try reader.parseStringValue()
                >> .typeMismatch(expectedType: String.self, codingPath: session.codingPath)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: Int.Type) throws(DecodingError) -> Int {
            try _decodeInteger(Int.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: Int8.Type) throws(DecodingError) -> Int8 {
            try _decodeInteger(Int8.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: Int16.Type) throws(DecodingError) -> Int16 {
            try _decodeInteger(Int16.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: Int32.Type) throws(DecodingError) -> Int32 {
            try _decodeInteger(Int32.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: Int64.Type) throws(DecodingError) -> Int64 {
            try _decodeInteger(Int64.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: Int128.Type) throws(DecodingError) -> Int128 {
            try _decodeInteger(Int128.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: UInt.Type) throws(DecodingError) -> UInt {
            try _decodeInteger(UInt.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: UInt8.Type) throws(DecodingError) -> UInt8 {
            try _decodeInteger(UInt8.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: UInt16.Type) throws(DecodingError) -> UInt16 {
            try _decodeInteger(UInt16.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: UInt32.Type) throws(DecodingError) -> UInt32 {
            try _decodeInteger(UInt32.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: UInt64.Type) throws(DecodingError) -> UInt64 {
            try _decodeInteger(UInt64.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: UInt128.Type) throws(DecodingError) -> UInt128 {
            try _decodeInteger(UInt128.self)
        }

        @usableFromInline
        func buildNumberOutOfRangeError(
            expected type: Any.Type,
            received: String,
        ) -> DecodingError {
            .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "Parsed JSON number <\(received)> does not fit in \(type).",
                    location: reader.location(),
                )
            )
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func _decodeInteger<T: FixedWidthInteger>(
            _ type: T.Type
        ) throws(DecodingError) -> T {
            _ = try reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: session.codingPath)

            let result =
                try reader.parseInteger(as: type)
                >> .typeMismatch(expectedType: T.self, codingPath: session.codingPath)
            switch result {
            case .value(let value):
                return value

            case .maybeFloatingPoint(hint: let hint):
                let double: JSONReader.FloatingPointResult<Double>
                switch hint {
                case nil:
                    double =
                        try reader.parseFloatingPoint(as: Double.self)
                        >> .typeMismatch(expectedType: T.self, codingPath: session.codingPath)

                case .infinity(let negative, let end):
                    reader.cursor = end
                    double = .value(negative ? -.infinity : .infinity)

                case .nan(_, let end):
                    reader.cursor = end
                    double = .value(.nan)
                }

                switch double {
                case .value(let double):
                    guard let integer = T(exactly: double) else {
                        throw .dataCorrupted(
                            .init(
                                codingPath: session.codingPath,
                                debugDescription: "Invalid number: \(String(double))",
                                location: reader.location(),
                            )
                        )
                    }

                    if double.magnitude
                        >= Double(sign: .plus, exponent: Double.significandBitCount + 1, significand: 1)
                    {
                        throw .dataCorrupted(
                            .init(
                                codingPath: session.codingPath,
                                debugDescription: "Invalid number: \(String(double))",
                                location: reader.location(),
                            )
                        )
                    }

                    return integer

                case .outOfRange(let received):
                    throw buildNumberOutOfRangeError(expected: type, received: received)
                }

            case .outOfRange(let received):
                throw buildNumberOutOfRangeError(expected: type, received: received)
            }
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: Float.Type) throws(DecodingError) -> Float {
            try _decodeFloatingPoint(Float.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: Double.Type) throws(DecodingError) -> Double {
            try _decodeFloatingPoint(Double.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: CGFloat.Type) throws(DecodingError) -> CGFloat {
            try _decodeFloatingPoint(CGFloat.self)
        }

        @inlinable
        @inline(always)
        @_lifetime(self: copy self)
        mutating func decode(_: Float16.Type) throws(DecodingError) -> Float16 {
            try _decodeFloatingPoint(Float16.self)
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func _decodeFloatingPoint<T: BinaryFloatingPoint>(
            _ type: T.Type
        ) throws(DecodingError) -> T {
            _ = try reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: session.codingPath)

            let result =
                try reader.parseFloatingPoint(as: type)
                >> .typeMismatch(expectedType: T.self, codingPath: session.codingPath)
            switch result {
            case .value(let value):
                return value

            case .outOfRange(let received):
                throw buildNumberOutOfRangeError(expected: type, received: received)
            }
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decodeNil() throws(DecodingError) -> Bool {
            let ch = try reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: session.codingPath)
            guard ch == ._n else {
                return false
            }

            try reader.parseNull() >> .dataCorrupted(codingPath: session.codingPath)
            return true
        }
    }

#endif
