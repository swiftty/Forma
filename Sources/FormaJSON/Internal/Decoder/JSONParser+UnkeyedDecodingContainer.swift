import Foundation
public import FormaCore

extension JSONParser {
    @inlinable
    @_lifetime(copy self)
    package mutating func container() throws(DecodingError) -> AnyUnkeyedDecodingContainer {
        try reader.parseArrayBeginning() >> .dataCorrupted(codingPath: session.codingPath)

        return AnyUnkeyedDecodingContainer(
            JSONUnkeyedContainer(session: session)
        )
    }
}

@usableFromInline
struct JSONUnkeyedContainer: UnkeyedDecodingContainer, ~Escapable {

    @inlinable
    @inline(always)
    var codingPath: CodingPath {
        session.codingPath
    }

    @usableFromInline
    var session: JSONParser.Session

    /// Whether the next `expectArrayInfix` call is the first one.
    @usableFromInline
    var isInitial: Bool

    /// The index assigned to the next field returned by `nextField()`.
    @usableFromInline
    var nextIndex: Int

    @usableFromInline
    @_lifetime(immortal)
    init(session: consuming JSONParser.Session) {
        self.session = session
        self.isInitial = true
        self.nextIndex = 0
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func nextField() throws(DecodingError) -> UnkeyedDecodingField? {
        // `self` is ~Escapable, so the shared session is copied into a local
        // before mutating the reader.
        let session = self.session
        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }

        guard
            try reader.expectArrayInfix(initial: isInitial)
                >> .dataCorrupted(codingPath: session.codingPath)
        else {
            return nil
        }
        isInitial = false

        let index = nextIndex
        nextIndex += 1
        return UnkeyedDecodingField(index: index)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func skipField(_ field: consuming UnkeyedDecodingField) throws(DecodingError) {
        // Consume first: `skipField` was called, so the field must not trap
        // in `Token.deinit` even when the guard or `skipValue()` throws below.
        // Debug-only: a consuming call on every field slows release decoding.
        #if DEBUG
            field.consume()
        #endif

        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }
        try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: consuming UnkeyedDecodingField,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context {
        // Consume first: `decodeField` was called, so the field must not trap
        // in `Token.deinit` even when the guard or the value decoding throws below.
        // Debug-only: a consuming call on every field slows release decoding.
        let index = field.index
        #if DEBUG
            field.consume()
        #endif

        // The reader is already at the start of this field's value, so the
        // value is decoded in the same pass that scanned the infix.
        session.push(.index(index))
        defer { session.pop() }

        var parser = JSONParser(session: session)
        return try Value.init(from: &parser, context: &context)
    }

}
