public import struct Foundation::CGFloat
public import struct Foundation::Data
public import struct Foundation::Date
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
    @_lifetime(immortal)
    mutating func nextField() throws(DecodingError) -> UnkeyedDecodingField? {
        // `self` is ~Escapable, so the shared session is copied into a local
        // before mutating the reader. The reader is written back at each
        // return point instead of with a `defer`, keeping `reader` in a
        // plain local.
        let session = self.session
        var reader = session.reader.pointee

        guard
            try reader.expectArrayInfix(initial: isInitial)
                >> .dataCorrupted(codingPath: session.codingPath)
        else {
            session.reader.pointee = reader
            return nil
        }
        isInitial = false

        let index = nextIndex
        nextIndex += 1
        session.reader.pointee = reader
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

    // MARK: - primitive field overloads

    /// Decodes a primitive element directly through the parser, without the
    /// `Decodable` indirection of the generic `decodeField(_:as:with:)`.
    /// The concrete type is known here, so the primitive parse inlines
    /// instead of dispatching through the `Decoder` witness.
    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func _decodePrimitiveField<Value: Decodable & ~Copyable>(
        _ field: consuming UnkeyedDecodingField,
        as type: Value.Type,
        pushCodingPath: Bool = false,
    ) throws(DecodingError) -> Value where Value.DecodingContext == Void {
        let index = field.index
        #if DEBUG
            field.consume()
        #endif

        var parser = JSONParser(session: session)
        if pushCodingPath {
            // Date and Data decoding can invoke user-supplied closures that
            // may observe `decoder.codingPath`, so the component is pushed
            // for them as in the generic form.
            session.push(.index(index))
            defer { session.pop() }
            return try parser.decode(type)
        }

        // The coding path component is not pushed for the successful parse:
        // a primitive parse never observes `decoder.codingPath`, and the
        // push/pop pair costs more than the parse itself. Errors get the
        // component appended instead (the parse pushed nothing, so the
        // error path holds only outer components), so error paths report
        // the same path as the generic `decodeField(_:as:with:)`.
        do {
            return try parser.decode(type)
        } catch {
            throw error.appending(.index(index))
        }
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Bool.Type) throws(DecodingError) -> Bool
    {
        try _decodePrimitiveField(field, as: Bool.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int.Type) throws(DecodingError) -> Int {
        try _decodePrimitiveField(field, as: Int.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int8.Type) throws(DecodingError) -> Int8
    {
        try _decodePrimitiveField(field, as: Int8.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int16.Type) throws(DecodingError)
        -> Int16
    {
        try _decodePrimitiveField(field, as: Int16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int32.Type) throws(DecodingError)
        -> Int32
    {
        try _decodePrimitiveField(field, as: Int32.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int64.Type) throws(DecodingError)
        -> Int64
    {
        try _decodePrimitiveField(field, as: Int64.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Int128.Type) throws(DecodingError)
        -> Int128
    {
        try _decodePrimitiveField(field, as: Int128.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt.Type) throws(DecodingError) -> UInt
    {
        try _decodePrimitiveField(field, as: UInt.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt8.Type) throws(DecodingError)
        -> UInt8
    {
        try _decodePrimitiveField(field, as: UInt8.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt16.Type) throws(DecodingError)
        -> UInt16
    {
        try _decodePrimitiveField(field, as: UInt16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt32.Type) throws(DecodingError)
        -> UInt32
    {
        try _decodePrimitiveField(field, as: UInt32.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt64.Type) throws(DecodingError)
        -> UInt64
    {
        try _decodePrimitiveField(field, as: UInt64.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: UInt128.Type) throws(DecodingError)
        -> UInt128
    {
        try _decodePrimitiveField(field, as: UInt128.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Float.Type) throws(DecodingError)
        -> Float
    {
        try _decodePrimitiveField(field, as: Float.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Double.Type) throws(DecodingError)
        -> Double
    {
        try _decodePrimitiveField(field, as: Double.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: CGFloat.Type) throws(DecodingError)
        -> CGFloat
    {
        try _decodePrimitiveField(field, as: CGFloat.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Float16.Type) throws(DecodingError)
        -> Float16
    {
        try _decodePrimitiveField(field, as: Float16.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: String.Type) throws(DecodingError)
        -> String
    {
        try _decodePrimitiveField(field, as: String.self)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Date.Type) throws(DecodingError) -> Date
    {
        try _decodePrimitiveField(field, as: Date.self, pushCodingPath: true)
    }

    @inlinable
    @inline(always)
    @_lifetime(self: copy self)
    mutating func decodeField(_ field: consuming UnkeyedDecodingField, as type: Data.Type) throws(DecodingError) -> Data
    {
        try _decodePrimitiveField(field, as: Data.self, pushCodingPath: true)
    }

}
