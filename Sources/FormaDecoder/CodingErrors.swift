public struct DecodingError: Error, Sendable {
    public enum Kind: Sendable {
        case dataCorrupted
        case typeMismatch(expectedTypeDescription: String, actualValueDescription: String)
    }

    public var kind: Kind
    public var codingPath: CodingPath
    public var location: ErrorLocation?
}

extension DecodingError {
    public static func dataCorrupted(
        at codingPath: CodingPath = .init(),
        debugDescription: String? = nil,
        sourceLocation: ErrorLocation? = nil,
    ) -> Self {
        .init(kind: .dataCorrupted, codingPath: codingPath, location: sourceLocation)
    }

    public static func typeMismatch(
        expectedTypeDescription: String,
        actualValueDescription: String,
        at codingPath: CodingPath = .init(),
        debugDescription: String? = nil,
        sourceLocation: ErrorLocation? = nil,
    ) -> Self {
        .init(
            kind: .typeMismatch(
                expectedTypeDescription: expectedTypeDescription,
                actualValueDescription: actualValueDescription,
            ),
            codingPath: codingPath,
            location: sourceLocation,
        )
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
    init(line: Int, column: Int) {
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
public enum EncodingError: Error, @unchecked Sendable {
    /// A value could not be encoded.
    ///
    /// - Parameters:
    ///   - value: The value that could not be encoded.
    ///   - context: Where and why encoding failed.
    case invalidValue(Any, Context)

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

#if SupportJSON
    // MARK: - JSONError
    @usableFromInline
    package struct JSONError: Error, Sendable {
        @usableFromInline
        package enum Kind: Sendable, Equatable {
            case unexpectedEndOfFile
            case unexpectedCharacter
            case invalidType
            case brokenJSON
        }

        package var kind: Kind
        package var location: ErrorLocation?

        @usableFromInline
        init(kind: Kind, location: ErrorLocation? = nil) {
            self.kind = kind
            self.location = location
        }
    }

    extension JSONError {
        @usableFromInline
        static var unexpectedEndOfFile: Self {
            JSONError(kind: .unexpectedEndOfFile)
        }

        @usableFromInline
        static func unexpectedCharacter(at location: Source.Location) -> Self {
            JSONError(
                kind: .unexpectedCharacter,
                location: .init(line: location.line, column: location.column),
            )
        }

        @usableFromInline
        static func invalidType(at location: Source.Location) -> Self {
            JSONError(
                kind: .invalidType,
                location: .init(line: location.line, column: location.column),
            )
        }

        @usableFromInline
        static func brokenJSON(at location: Source.Location) -> Self {
            JSONError(
                kind: .brokenJSON,
                location: .init(line: location.line, column: location.column),
            )
        }
    }

    @usableFromInline
    enum _DecodingErrorTag {
        case dataCorrupted(codingPath: CodingPath = .init())
        case typeMismatch(expectedTypeDescription: String, codingPath: CodingPath = .init())
    }

    @usableFromInline
    func >> <T>(
        _ body: @autoclosure () throws(JSONError) -> T,
        tag: @autoclosure () -> _DecodingErrorTag,
    ) throws(DecodingError) -> T {
        do {
            return try body()
        } catch {
            switch tag() {
            case .dataCorrupted(let codingPath):
                throw .dataCorrupted(at: codingPath, sourceLocation: error.location)

            case .typeMismatch(let expectedTypeDescription, let codingPath):
                switch error.kind {
                case .invalidType:
                    throw .typeMismatch(
                        expectedTypeDescription: expectedTypeDescription,
                        actualValueDescription: "invalid type",
                        at: codingPath,
                        sourceLocation: error.location,
                    )

                case .brokenJSON, .unexpectedCharacter:
                    throw .typeMismatch(
                        expectedTypeDescription: expectedTypeDescription,
                        actualValueDescription: "invalid type",
                        at: codingPath,
                        sourceLocation: error.location,
                    )

                case .unexpectedEndOfFile:
                    throw .dataCorrupted(at: codingPath, sourceLocation: error.location)
                }
            }
        }
    }

#endif
