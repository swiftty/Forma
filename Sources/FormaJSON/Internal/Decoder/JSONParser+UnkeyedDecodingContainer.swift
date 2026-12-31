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

    /// The index of the field returned by `nextField()` whose value has
    /// not been decoded or skipped yet, if any.
    @usableFromInline
    var pendingIndex: Int?

    @usableFromInline
    @_lifetime(immortal)
    init(session: consuming JSONParser.Session) {
        self.session = session
        self.isInitial = true
        self.nextIndex = 0
        self.pendingIndex = nil
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func nextField() throws(DecodingError) -> UnkeyedDecodingField? {
        // `self` is ~Escapable, so the shared session is copied into a local
        // before mutating the reader.
        let session = self.session
        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }

        // A field whose value was neither decoded nor skipped is skipped
        // now, so the reader is always positioned at the next infix.
        if pendingIndex != nil {
            try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
            pendingIndex = nil
        }

        guard
            try reader.expectArrayInfix(initial: isInitial)
                >> .dataCorrupted(codingPath: session.codingPath)
        else {
            return nil
        }
        isInitial = false

        let index = nextIndex
        nextIndex += 1
        pendingIndex = index
        return UnkeyedDecodingField(index: index)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func skipField(_ field: UnkeyedDecodingField) throws(DecodingError) {
        guard pendingIndex == field._index else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "The field does not belong to this container.",
                    location: session.reader.pointee.location(),
                )
            )
        }
        pendingIndex = nil

        var reader = session.reader.pointee
        defer { session.reader.pointee = reader }
        try reader.skipValue() >> .dataCorrupted(codingPath: session.codingPath)
    }

    @inlinable
    @_lifetime(self: copy self)
    mutating func decodeField<Value: Decodable & ~Copyable, Context: ~Copyable & ~Escapable>(
        _ field: UnkeyedDecodingField,
        as type: Value.Type,
        with context: inout Context,
    ) throws(DecodingError) -> Value
    where Value.DecodingContext == Context {
        guard pendingIndex == field._index else {
            throw .dataCorrupted(
                .init(
                    codingPath: session.codingPath,
                    debugDescription: "The field does not belong to this container.",
                    location: session.reader.pointee.location(),
                )
            )
        }
        pendingIndex = nil

        // The reader is already at the start of this field's value, so the
        // value is decoded in the same pass that scanned the infix.
        session.push(.index(field._index))
        defer { session.pop() }

        var parser = JSONParser(session: session)
        return try Value.init(from: &parser, context: &context)
    }

}
