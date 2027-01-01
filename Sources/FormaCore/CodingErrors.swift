/// A value could not be decoded.
///
/// The interface follows `Swift.DecodingError`: each case carries a
/// ``Context``. The context uses this library's ``CodingPath`` instead of an
/// array of coding keys, and records the location of the failure in the source.
public enum DecodingError: Error, Sendable {
    /// A value of the given type could not be decoded because it had the wrong type.
    case typeMismatch(Any.Type, Context)

    /// A value of the given type was expected but not found.
    case valueNotFound(Any.Type, Context)

    /// A keyed value could not be found.
    ///
    /// Ideally this would be `any CodingKey`, matching `Swift.DecodingError`.
    /// It is a concrete `CodingPath.Component` instead because a non-error
    /// existential payload in this enum crashes the Swift 6.4 optimizer
    /// (EagerSpecializer) when `JSONParser.decodeStringKeyedDictionary` is
    /// specialized. Switch back to `any CodingKey` once the compiler bug is
    /// fixed.
    case keyNotFound(CodingPath.Component, Context)

    /// The data is corrupted.
    case dataCorrupted(Context)

    /// The context of a decoding failure.
    public struct Context: Sendable {
        /// The path to the value that failed to decode, from the root.
        public let codingPath: CodingPath

        /// A human-readable description of the failure.
        public let debugDescription: String

        /// The error that caused this one, if any.
        public let underlyingError: any Error?

        /// The location in the decoded source, when known.
        public let location: ErrorLocation?

        public init(
            codingPath: CodingPath,
            debugDescription: String = "",
            underlyingError: any Error? = nil,
            location: ErrorLocation? = nil,
        ) {
            self.codingPath = codingPath
            self.debugDescription = debugDescription
            self.underlyingError = underlyingError
            self.location = location
        }
    }
}

extension DecodingError {
    /// Returns this error with `component` appended to its coding path.
    @usableFromInline
    package func appending(_ component: CodingPath.Component) -> DecodingError {
        var path = codingPath
        path.components.append(component)
        switch self {
        case .typeMismatch(let type, let context):
            return .typeMismatch(
                type,
                .init(
                    codingPath: path,
                    debugDescription: context.debugDescription,
                    underlyingError: context.underlyingError,
                    location: context.location,
                ),
            )

        case .valueNotFound(let type, let context):
            return .valueNotFound(
                type,
                .init(
                    codingPath: path,
                    debugDescription: context.debugDescription,
                    underlyingError: context.underlyingError,
                    location: context.location,
                ),
            )

        case .keyNotFound(let key, let context):
            return .keyNotFound(
                key,
                .init(
                    codingPath: path,
                    debugDescription: context.debugDescription,
                    underlyingError: context.underlyingError,
                    location: context.location,
                ),
            )

        case .dataCorrupted(let context):
            return .dataCorrupted(
                .init(
                    codingPath: path,
                    debugDescription: context.debugDescription,
                    underlyingError: context.underlyingError,
                    location: context.location,
                )
            )
        }
    }

}

extension DecodingError {
    /// The path to the value that failed to decode, from the root.
    public var codingPath: CodingPath {
        switch self {
        case .typeMismatch(_, let context),
            .valueNotFound(_, let context),
            .keyNotFound(_, let context),
            .dataCorrupted(let context):
            return context.codingPath
        }
    }
}

/// A human-readable source location.
///
/// `line` and `column` are 1-based, and `column` counts extended grapheme
/// clusters (Swift's `Character`), matching ``Source/Location``.
public struct ErrorLocation: Equatable, Hashable, Sendable {
    public var line: Int
    public var column: Int

    @usableFromInline
    package init(line: Int, column: Int) {
        self.line = line
        self.column = column
    }
}

/// A value could not be encoded.
///
/// The interface follows `Swift.EncodingError`: an `invalidValue` case
/// carrying the offending value and a ``Context``. The context uses this
/// library's ``CodingPath`` instead of an array of coding keys.
///
/// `Error` implies `Sendable`, but the carried value is type-erased and may
/// not be `Sendable`, hence the unchecked conformance (the value exists for
/// diagnostics only).
public enum EncodingError: Error, Sendable {
    /// A value could not be encoded.
    ///
    /// - Parameters:
    ///   - value: The value that could not be encoded.
    ///   - context: Where and why encoding failed.
    case invalidValue(any Sendable, Context)

    /// The context of an encoding failure.
    public struct Context: Sendable {
        /// The path to the value that failed to encode, from the root.
        public let codingPath: CodingPath

        /// A human-readable description of the failure.
        public let debugDescription: String

        /// The error that caused this one, if any.
        public let underlyingError: any Error?

        public init(
            codingPath: CodingPath,
            debugDescription: String = "",
            underlyingError: any Error? = nil,
        ) {
            self.codingPath = codingPath
            self.debugDescription = debugDescription
            self.underlyingError = underlyingError
        }
    }
}
