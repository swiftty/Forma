#if SupportJSON
    public import struct Foundation::CGFloat

    @usableFromInline
    package struct JSONParser: Decoder, ~Escapable {
        @usableFromInline
        package var codingPath: CodingPath {
            session.codingPath
        }

        @usableFromInline
        var state: ParsingState

        /// The mutable decoding progress shared with the type-erased containers.
        ///
        /// The container wrappers are stored in an existential whose inline buffer
        /// is three words. `RawSpan` cannot live in a class, so the immutable span
        /// stays in the container and everything that changes while decoding lives
        /// here. A container then consists of the span (16 bytes) and this
        /// reference (8 bytes) and is stored inline instead of being boxed.
        @usableFromInline
        var session: Session

        @usableFromInline
        @_lifetime(copy state)
        init(state: consuming ParsingState, options: UnsafePointer<JSONDecoder.Options>) {
            let session = Session(
                cursor: state.reader.cursor,
                depth: 0,
                codingPath: .init(),
                isKnownUTF8: state.reader.source.isKnownUTF8,
                options: options,
            )
            self.state = state
            self.session = session
        }

        @usableFromInline
        @_lifetime(copy state)
        init(state: consuming ParsingState, session: Session) {
            self.state = state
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
            @usableFromInline
            var cursor: Cursor

            @usableFromInline
            var depth: Int

            @usableFromInline
            var codingPath: CodingPath

            @usableFromInline
            let isKnownUTF8: Bool

            @usableFromInline
            var options: UnsafePointer<JSONDecoder.Options>

            @usableFromInline
            init(
                cursor: Cursor,
                depth: Int,
                codingPath: CodingPath,
                isKnownUTF8: Bool,
                options: UnsafePointer<JSONDecoder.Options>,
            ) {
                self.cursor = cursor
                self.depth = depth
                self.codingPath = codingPath
                self.isKnownUTF8 = isKnownUTF8
                self.options = options
            }

            @usableFromInline
            func push(_ component: CodingPath.Component) {
                codingPath.append(component)
            }

            @usableFromInline
            func pop() {
                codingPath.removeLast()
            }
        }
    }

    package extension JSONParser {
        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode<T>(_ type: T.Type, with context: inout T.DecodingContext) throws(DecodingError) -> T
        where T: Decodable, T: ~Copyable {
            try T.init(from: &self, context: &context)
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode<Element>(
            _ type: [Element].Type,
            with context: inout Element.DecodingContext,
        ) throws(DecodingError) -> [Element]
        where Element: Decodable {
            try state.reader.parseArrayBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            guard try state.reader.expectArrayInfix(initial: true) >> .dataCorrupted(codingPath: session.codingPath)
            else {
                return []
            }

            var result: [Element] = []

            repeat {
                session.push(.index(result.count))
                defer { session.pop() }

                let value = try decode(Element.self, with: &context)
                result.append(value)
            } while try state.reader.expectArrayInfix(initial: false) >> .dataCorrupted(codingPath: session.codingPath)

            return result
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode<let size: Int, Element>(
            _ type: InlineArray<size, Element>.Type,
            with context: inout Element.DecodingContext,
        ) throws(DecodingError) -> InlineArray<size, Element>
        where Element: Decodable {
            try state.reader.parseArrayBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            let result = try InlineArray<size, Element>({ (index: Int) throws(DecodingError) -> Element in
                session.push(.index(index))
                defer { session.pop() }

                guard
                    try state.reader.expectArrayInfix(initial: index == 0)
                        >> .dataCorrupted(codingPath: session.codingPath)
                else {
                    throw .dataCorrupted(
                        .init(
                            codingPath: session.codingPath,
                            debugDescription: "Expected \(size) elements for \(type), but the array ended early.",
                            location: state.reader.location(),
                        )
                    )
                }

                return try decode(Element.self, with: &context)
            })

            guard
                try state.reader.expectArrayInfix(initial: result.isEmpty)
                    >> .dataCorrupted(codingPath: session.codingPath)
            else {
                return result
            }

            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "Expected \(size) elements for \(type), but the array contains more.",
                    location: state.reader.location(),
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
            // The generic loop runs without specialization, so common concrete
            // shapes get a fully specialized path.
            if Key.self == String.self,
                case .useDefaultKeys = session.options.pointee.keyDecodingStrategy
            {
                let result = try decodeStringKeyedDictionary(Value.self, with: &context)
                return unsafeBitCast(result, to: [Key: Value].self)
            }

            try state.reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            var result: [Key: Value] = [:]
            guard
                try state.reader.expectDictionaryInfix(initial: true) >> .dataCorrupted(codingPath: session.codingPath)
            else {
                return result
            }

            let keyDecodingStrategy = session.options.pointee.keyDecodingStrategy

            repeat {
                let stringKey =
                    try state.reader.parseStringOrIdentifierValue()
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
                            location: state.reader.location(),
                        )
                    )
                }

                try state.reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: session.codingPath)

                let value = try decode(Value.self, with: &context)
                result[key] = value
            } while try state.reader.expectDictionaryInfix(initial: false)
                >> .dataCorrupted(codingPath: session.codingPath)

            return result
        }

        // Note: Do not add `@_specialize` here. The Swift 6.4 optimizer
        // (EagerSpecializer) crashes while specializing this function, so the
        // specialization hints are intentionally omitted.
        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decodeStringKeyedDictionary<Value: Decodable>(
            _ valueType: Value.Type,
            with context: inout Value.DecodingContext,
        ) throws(DecodingError) -> [String: Value] {
            try state.reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            var result: [String: Value] = [:]
            guard
                try state.reader.expectDictionaryInfix(initial: true) >> .dataCorrupted(codingPath: session.codingPath)
            else {
                return result
            }

            repeat {
                let key =
                    try state.reader.parseStringOrIdentifierValue()
                    >> .typeMismatch(expectedType: String.self, codingPath: session.codingPath)

                session.push(.stringKey(key))
                defer { session.pop() }

                try state.reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: session.codingPath)
                result[key] = try decode(Value.self, with: &context)
            } while try state.reader.expectDictionaryInfix(initial: false)
                >> .dataCorrupted(codingPath: session.codingPath)

            return result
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

            try state.reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: session.codingPath)

            guard
                try state.reader.expectDictionaryInfix(initial: true) >> .dataCorrupted(codingPath: session.codingPath)
            else {
                return [:]
            }

            let keyDecodingStrategy = session.options.pointee.keyDecodingStrategy
            var result: [(Key, Value)] = []

            repeat {
                let stringKey =
                    try state.reader.parseStringOrIdentifierValue()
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
                            location: state.reader.location(),
                        )
                    )
                }

                try state.reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: session.codingPath)

                let value = try decode(Value.self, with: &context)
                result.append((key, value))
            } while try state.reader.expectDictionaryInfix(initial: false)
                >> .dataCorrupted(codingPath: session.codingPath)

            return asKeyValuePairs(result)
        }
    }

    package extension JSONParser {
        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode(_: Bool.Type) throws(DecodingError) -> Bool {
            _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: session.codingPath)
            return try state.reader.parseBool()
                >> .typeMismatch(expectedType: Bool.self, codingPath: session.codingPath)
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func decode(_: String.Type) throws(DecodingError) -> String {
            _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: session.codingPath)
            return try state.reader.parseStringValue()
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
                    location: state.reader.location(),
                )
            )
        }

        @usableFromInline
        @_lifetime(self: copy self)
        mutating func _decodeInteger<T: FixedWidthInteger>(
            _ type: T.Type
        ) throws(DecodingError) -> T {
            _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: session.codingPath)

            let result =
                try state.reader.parseInteger(as: type)
                >> .typeMismatch(expectedType: T.self, codingPath: session.codingPath)
            switch result {
            case .value(let value):
                return value

            case .maybeFloatingPoint(hint: let hint):
                let double: JSONReader.FloatingPointResult<Double>
                switch hint {
                case nil:
                    double =
                        try state.reader.parseFloatingPoint(as: Double.self)
                        >> .typeMismatch(expectedType: T.self, codingPath: session.codingPath)

                case .infinity(let negative, let end):
                    state.reader.cursor = end
                    double = .value(negative ? -.infinity : .infinity)

                case .nan(_, let end):
                    state.reader.cursor = end
                    double = .value(.nan)
                }

                switch double {
                case .value(let double):
                    guard let integer = T(exactly: double) else {
                        throw .dataCorrupted(
                            .init(
                                codingPath: session.codingPath,
                                debugDescription: "Invalid number: \(String(double))",
                                location: state.reader.location(),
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
                                location: state.reader.location(),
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
            _ = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: session.codingPath)

            let result =
                try state.reader.parseFloatingPoint(as: type)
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
            let ch = try state.reader.consumeWhitespaceAndPeek() >> .dataCorrupted(codingPath: session.codingPath)
            guard ch == ._n else {
                return false
            }

            try state.reader.parseNull() >> .dataCorrupted(codingPath: session.codingPath)
            return true
        }
    }

    extension JSONParser {

        /// The span-bound reader that walks the JSON bytes.
        ///
        /// Everything shared between copies of the parser (cursor checkpoint,
        /// coding path, options) lives in `Session`; this type carries only the
        /// reader, whose cursor is the working copy used while parsing.
        @usableFromInline
        struct ParsingState: ~Escapable {
            @usableFromInline
            var reader: JSONReader

            @usableFromInline
            var isEOF: Bool {
                reader.source.isEOF(reader.cursor)
            }

            @usableFromInline
            @_lifetime(copy reader)
            init(reader: consuming JSONReader) {
                self.reader = reader
            }

            @usableFromInline
            @_lifetime(copy span)
            init(span: RawSpan, session: borrowing Session) {
                self.reader = JSONReader(
                    source: Source(span: span, isKnownUTF8: session.isKnownUTF8),
                    cursor: session.cursor,
                )
            }
        }
    }
#endif
