import Foundation

extension JSONParser {
    @usableFromInline
    @_lifetime(self: copy self)
    package mutating func decode<T: ~Copyable>(
        body: (inout AnyUnkeyedDecodingContainer) throws(DecodingError) -> T
    ) throws(DecodingError) -> T {
        try state.reader.parseArrayBeginning() >> .dataCorrupted(codingPath: state.codingPath)

        var container = AnyUnkeyedDecodingContainer(JSONUnkeyedContainer(state: state, options: options))
        let result = try body(&container)

        self = (container.inner as! JSONUnkeyedContainer).parser()
        return result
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
        _ props: (repeat (index: Int, value: ContainerValueDecoder<each T, Void>)),
    ) throws(DecodingError) -> U {
        guard var jsonContainer = inner as? JSONUnkeyedContainer else {
            return try inner.decode(with: &context, to: body, (repeat each props))
        }

        let result = try jsonContainer.decode(with: &context, to: body, (repeat each props))
        inner = jsonContainer
        return result
    }
}

@usableFromInline
struct JSONUnkeyedContainer: UnkeyedDecodingContainer, ~Escapable {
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

        var decoders: [Int: ContainerValueDecoder<Any, Context>] = [:]
        _ =
            (repeat decoders.updateValue(
                ContainerValueDecoder(
                    decodeJSON: { decoder, context throws(DecodingError) in
                        try (each props).value(&decoder, with: &context)
                    }
                ),
                forKey: (each props).index,
            ))

        var results: [Int: Any] = [:]
        var isInitial = true
        var index = 0

        while try state.reader.expectArrayInfix(initial: isInitial) >> .dataCorrupted(codingPath: state.codingPath) {
            defer { isInitial = false }

            state.push(.index(index))
            defer { state.pop() }
            defer { index += 1 }

            guard let decoder = decoders[index] else {
                try state.reader.skipValue() >> .dataCorrupted(codingPath: state.codingPath)
                continue
            }

            var valueParser = JSONParser(state: state, options: options)
            let value = try decoder(&valueParser, with: &context)
            results[index] = value
            state = valueParser.state
        }

        func cast<Ti>(_ index: Int) throws(DecodingError) -> Ti {
            guard let value = results[index] else {
                var codingPath = state.codingPath
                codingPath.append(.index(index))
                throw .dataCorrupted(
                    at: codingPath,
                    debugDescription: "Expected a value at index \(index), but the array ended early.",
                    sourceLocation: state.reader.location(),
                )
            }
            return value as! Ti
        }

        return try body(repeat cast((each props).index))
    }
}
