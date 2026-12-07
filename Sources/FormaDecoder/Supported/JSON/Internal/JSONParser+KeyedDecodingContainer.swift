import Foundation

extension JSONParser {
    @usableFromInline
    @_lifetime(self: copy self)
    package mutating func decode<Key: CodingKey, T: ~Copyable>(
        keyedBy type: Key.Type,
        body: (inout AnyKeyedDecodingContainer<Key>) throws(DecodingError) -> T,
    ) throws(DecodingError) -> T {
        try state.reader.parseDictionaryBeginning() >> .dataCorrupted(codingPath: state.codingPath)

        var container = AnyKeyedDecodingContainer<Key>(JSONKeyedDecodingContainer(state: state, options: options))
        let result = try body(&container)

        self = (container.inner as! JSONKeyedDecodingContainer<Key>).parser()
        return result
    }
}

// MARK: - specialized forwarding

// The protocol requirement is reached through an existential, which forces the
// generic pack body to run without specialization (runtime tuple metadata,
// value-witness copies and generic metadata instantiation). For the JSON
// container the concrete type is known, and this overload is resolved
// statically by the compiler. It re-enters the specialized implementation and
// therefore keeps the type-erased API but restores static specialization.
extension AnyKeyedDecodingContainer {

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<each T, U: ~Copyable>(
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Void>)),
    ) throws(DecodingError) -> U {
        guard var jsonContainer = inner as? JSONKeyedDecodingContainer<Key> else {
            var context: Void = ()
            return try inner.decode(with: &context, to: body, (repeat each props))
        }

        let result = try jsonContainer.decode(to: body, (repeat each props))
        inner = jsonContainer
        return result
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    public mutating func decode<each T, U: ~Copyable>(
        with context: inout Void,
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Void>)),
    ) throws(DecodingError) -> U {
        guard var jsonContainer = inner as? JSONKeyedDecodingContainer<Key> else {
            return try inner.decode(with: &context, to: body, (repeat each props))
        }

        let result = try jsonContainer.decode(with: &context, to: body, (repeat each props))
        inner = jsonContainer
        return result
    }
}

@usableFromInline
struct JSONKeyedDecodingContainer<Key: CodingKey>: KeyedDecodingContainer, ~Escapable {

    @usableFromInline
    var state: JSONParser.ParsingState

    @usableFromInline
    var options: Ref<JSONDecoder.Options>

    @usableFromInline
    @_lifetime(copy state, copy options)
    init(state: consuming JSONParser.ParsingState, options: consuming Ref<JSONDecoder.Options>) {
        self.state = state
        self.options = options
    }

    @usableFromInline
    @_lifetime(copy self)
    consuming func parser() -> JSONParser {
        JSONParser(state: state, options: options)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decode<Context: ~Copyable & ~Escapable, each T, U: ~Copyable>(
        with context: inout Context,
        to body: (repeat each T) -> U,
        _ props: (repeat (key: Key, value: ContainerValueDecoder<each T, Context>)),
    ) throws(DecodingError) -> U {
        // Keyed containers usually have a handful of properties. A plain array
        // of keys avoids the allocation and hashing of dictionaries. Property
        // decoders stay in the pack and are selected with a runtime index while
        // expanding the pack, which avoids erasing each property to a closure.
        var keys = UniqueArray<Key>(minimumCapacity: 8)
        repeat keys.append((each props).key)

        let keyDecodingStrategy = options.value.keyDecodingStrategy
        let usesDefaultKeys: Bool
        if case .useDefaultKeys = keyDecodingStrategy { usesDefaultKeys = true } else { usesDefaultKeys = false }

        var results = UniqueArray<Any?>(repeating: nil, count: keys.count)
        var nextKeyIndex = 0
        var isInitial = true
        while try state.reader.expectDictionaryInfix(initial: isInitial) >> .dataCorrupted(codingPath: state.codingPath)
        {
            defer { isInitial = false }

            let keyToken =
                try state.reader.parseStringOrIdentifierRange()
                >> .typeMismatch(expectedTypeDescription: "string", codingPath: state.codingPath)

            // Fast path: unescaped keys under the default strategy can be
            // compared against the property keys as raw bytes, without
            // materializing a `String` for every key.
            if _fastPath(usesDefaultKeys) {
                if case .range(let range, false) = keyToken {
                    // Properties and encoded keys usually appear in the same order.
                    // Check the next expected key first and only search when needed.
                    var index: Int?
                    if _fastPath(
                        nextKeyIndex < keys.count
                            && keys[nextKeyIndex].intValue == nil
                            && state.reader.source.bytesEqual(range, keys[nextKeyIndex].stringValue.utf8)
                    ) {
                        index = nextKeyIndex
                        nextKeyIndex += 1
                    } else {
                        for i in 0..<keys.count
                        where keys[i].intValue == nil
                            && state.reader.source.bytesEqual(range, keys[i].stringValue.utf8)
                        {
                            index = i
                            break
                        }
                    }

                    if let index {
                        state.push(.init(key: keys[index]))
                        defer { state.pop() }

                        try state.reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: state.codingPath)

                        var valueParser = JSONParser(state: state, options: options)
                        var propertyIndex = 0
                        repeat results[index] =
                            (nextPackIndex(&propertyIndex) == index
                                ? (try (each props).value(&valueParser, with: &context) as Any) : results[index])
                        state = valueParser.state
                        continue
                    }
                }
            }

            let stringKey =
                try state.reader.source.string(of: keyToken)
                >> .typeMismatch(expectedTypeDescription: "string", codingPath: state.codingPath)

            let hintKey: AnyCodingKey
            switch keyDecodingStrategy {
            case .useDefaultKeys:
                hintKey = AnyCodingKey(stringValue: stringKey)

            case .convertFromSnakeCase:
                hintKey = AnyCodingKey(stringValue: stringKey.lowerCamelCaseFromSnakeCase())

            case .custom(let converter):
                // Only custom strategies observe the coding path, so avoid
                // building a new path for the common strategies.
                hintKey = AnyCodingKey(converter(state.codingPath.appending(.stringKey(stringKey))))
            }

            state.push(.init(key: hintKey))
            defer { state.pop() }

            try state.reader.expectDictionaryKeySeparator() >> .dataCorrupted(codingPath: state.codingPath)

            guard let key = hintKey.convert(to: Key.self) else {
                try state.reader.skipValue() >> .dataCorrupted(codingPath: state.codingPath)
                continue
            }

            // Properties and encoded keys usually appear in the same order.
            // Check the next expected key first and only search when needed.
            let index: Int?
            if nextKeyIndex < keys.count,
                keys[nextKeyIndex].stringValue == key.stringValue,
                keys[nextKeyIndex].intValue == key.intValue
            {
                index = nextKeyIndex
                nextKeyIndex += 1
            } else {
                index = keys.firstIndex(where: {
                    $0.stringValue == key.stringValue && $0.intValue == key.intValue
                })
            }

            guard let index else {
                try state.reader.skipValue() >> .dataCorrupted(codingPath: state.codingPath)
                continue
            }

            var valueParser = JSONParser(state: state, options: options)
            var propertyIndex = 0
            repeat results[index] =
                (nextPackIndex(&propertyIndex) == index
                    ? (try (each props).value(&valueParser, with: &context) as Any) : results[index])
            state = valueParser.state
        }

        func cast<Ti>(_ type: Key, _ index: inout Int) throws(DecodingError) -> Ti {
            let stored = results[index]
            index += 1
            // A single conditional cast covers both the type check and the
            // conversion. A missing value stays nil and therefore still fails
            // for non-optional properties while producing nil for optionals.
            guard let value = stored as? Ti else {
                throw .dataCorrupted(
                    at: state.codingPath.appending(.init(key: type)),
                    debugDescription:
                        "Expected a value for key \(String(reflecting: type.stringValue)), but the key was not found.",
                    sourceLocation: state.reader.location(),
                )
            }
            return value
        }

        var castIndex = 0
        return body(repeat try cast((each props).key, &castIndex))
    }
}

@inlinable
@inline(always)
func nextPackIndex(_ index: inout Int) -> Int {
    defer { index += 1 }
    return index
}

// MARK: -
extension UniqueArray {
    @inlinable
    @inline(always)
    func firstIndex(where condition: (Element) -> Bool) -> Index? {
        for i in indices where condition(self[i]) {
            return i
        }
        return nil
    }
}
