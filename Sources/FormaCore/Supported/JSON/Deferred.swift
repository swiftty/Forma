/// A value whose decoding can be postponed until the enclosing decode finishes.
///
/// Recursive documents nest one value per level, and decoding each level before
/// returning from the parent's initializer uses one stack frame per level.
/// When the decoder supports it, `Deferred` captures the value's source range
/// instead. The JSON decoder resolves the captured values from a worklist after
/// the root value has been decoded, so the call stack never grows with the
/// nesting depth.
///
/// Values decoded by a decoder without deferred support are decoded eagerly.
@propertyWrapper
public struct Deferred<Value> {
    /// The shared state of a captured value. It is a class so the parent's
    /// copy and the worklist observe the same resolved value, and so a
    /// recursive `Value` is stored on the heap instead of inline.
    @usableFromInline
    final class Pending {
        @usableFromInline
        var value: Value?

        @usableFromInline
        var isResolved = false

        @usableFromInline
        init() {}
    }

    @usableFromInline
    enum Storage {
        /// A resolved `nil`. It has no payload, so absent optional members
        /// cost no allocation.
        case resolvedNil

        case pending(Pending)
    }

    @usableFromInline
    var storage: Storage

    /// Creates a resolved deferred value.
    public init(_ value: Value) {
        let pending = Pending()
        pending.value = value
        pending.isResolved = true
        self.storage = .pending(pending)
    }

    public init(wrappedValue: Value) {
        self.init(wrappedValue)
    }

    /// The implicit default of a wrapped property. It is allocation-free and
    /// represents a resolved `nil`, which is only meaningful when `Value` is
    /// optional; accessing a non-optional value created this way traps.
    public init() {
        self.storage = .resolvedNil
    }

    public var wrappedValue: Value {
        get { value }
        set { value = newValue }
    }

    /// The decoded value.
    ///
    /// - Precondition: The value has been resolved, either eagerly or by the
    ///   decoder's deferred worklist.
    public var value: Value {
        get {
            switch storage {
            case .resolvedNil:
                guard let nilValue = Optional<Any>.none as? Value else {
                    preconditionFailure("Deferred value accessed before it was decoded")
                }
                return nilValue

            case .pending(let pending):
                precondition(pending.isResolved, "Deferred value accessed before it was decoded")
                return pending.value!
            }
        }
        set {
            switch storage {
            case .resolvedNil:
                let pending = Pending()
                pending.value = newValue
                pending.isResolved = true
                storage = .pending(pending)

            case .pending(let pending):
                pending.value = newValue
                pending.isResolved = true
            }
        }
    }
}

extension Deferred where Value: ExpressibleByNilLiteral {
    public init(nilLiteral: ()) {
        self.storage = .resolvedNil
    }

    /// A resolved `nil` that does not allocate.
    public static var resolvedNil: Self { Self(nilLiteral: ()) }
}

extension Deferred: Decodable where Value: Decodable, Value.DecodingContext == Void {
    public typealias DecodingContext = Void

    public init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout Void,
    ) throws(DecodingError) {
        #if SupportJSON
            // JSONParser shares its mutable state through its session, so a
            // copy obtained by the cast still advances the caller's reader.
            if var parser = decoder as? JSONParser {
                let driver: DeferredDriver
                if let existing = parser.session.deferredDriver {
                    driver = existing
                } else {
                    driver = DeferredDriver()
                    parser.session.deferredDriver = driver
                }

                var reader = parser.reader
                let start: Cursor
                do {
                    _ = try reader.consumeWhitespaceAndPeek()
                    start = reader.cursor
                    try reader.skipValue()
                } catch {
                    throw .dataCorrupted(
                        .init(
                            codingPath: parser.codingPath,
                            debugDescription: error.debugDescription,
                            underlyingError: error,
                            location: error.location,
                        )
                    )
                }
                let end = reader.cursor
                parser.reader = reader

                let source = reader.source
                let options = parser.session.options.pointee
                let codingPath = parser.codingPath
                let pending = Pending()
                self.storage = .pending(pending)
                driver.pending.append { [unowned driver] in
                    try Self.resolve(
                        pending,
                        source: source.extracting(unchecked: start..<end),
                        options: options,
                        codingPath: codingPath,
                        driver: driver,
                    )
                }
                return
            }
        #endif

        let pending = Pending()
        pending.value = try Value(from: &decoder, context: &context)
        pending.isResolved = true
        self.storage = .pending(pending)
    }

    #if SupportJSON
        private static func resolve(
            _ pending: Pending,
            source: Source,
            options: JSONDecoder.Options,
            codingPath: CodingPath,
            driver: DeferredDriver,
        ) throws(DecodingError) {
            var reader = JSONReader(source: source, cursor: .zero)
            try withUnsafeMutablePointer(to: &reader) { reader throws(DecodingError) in
                try withUnsafePointer(to: options) { options throws(DecodingError) in
                    var parser = JSONParser(reader: reader, options: options)
                    parser.session.deferredDriver = driver
                    parser.session.codingPath = codingPath
                    var context: Void = ()
                    let value = try Value.init(from: &parser, context: &context)
                    pending.value = value
                    pending.isResolved = true
                }
            }
        }
    #endif
}

extension Deferred: Encodable where Value: Encodable {
    public typealias EncodingContext = Value.EncodingContext

    public func encode(
        to encoder: inout some Encoder & ~Copyable & ~Escapable,
        with context: inout Value.EncodingContext,
    ) throws(EncodingError) {
        try value.encode(to: &encoder, with: &context)
    }
}

extension Deferred: Swift::Decodable where Value: Swift::Decodable {
    public init(from decoder: any Swift::Decoder) throws {
        self.init(try Value(from: decoder))
    }
}

extension Deferred: Swift::Encodable where Value: Swift::Encodable {
    public func encode(to encoder: any Swift::Encoder) throws {
        try value.encode(to: encoder)
    }
}

extension Deferred: Equatable where Value: Equatable {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.value == rhs.value
    }
}

extension Deferred: Hashable where Value: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(value)
    }
}

extension Deferred: CustomReflectable {
    public var customMirror: Mirror {
        Mirror(reflecting: value)
    }
}

#if SupportJSON
    /// A heap-allocated worklist of deferred decodes.
    ///
    /// It lives in the parser's session so every nested decode shares it, and it
    /// is drained by the outermost ``JSONDecoder`` call.
    @usableFromInline
    final class DeferredDriver {
        @usableFromInline
        var pending: [() throws -> Void] = []

        @usableFromInline
        init() {}

        @usableFromInline
        func run() throws(DecodingError) {
            while let work = pending.popLast() {
                do {
                    try work()
                } catch let error as DecodingError {
                    throw error
                } catch {
                    throw .dataCorrupted(
                        .init(
                            codingPath: .init(),
                            debugDescription: "\(error)",
                            underlyingError: error,
                        )
                    )
                }
            }
        }
    }
#endif
