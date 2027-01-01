import FormaCore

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

    @usableFromInline
    package var kind: Kind
    @usableFromInline
    package var location: ErrorLocation?

    @usableFromInline
    init(kind: Kind, location: ErrorLocation? = nil) {
        self.kind = kind
        self.location = location
    }
}

extension JSONError {
    @usableFromInline
    var debugDescription: String {
        switch kind {
        case .unexpectedEndOfFile:
            return "Unexpected end of the JSON input."
        case .unexpectedCharacter:
            return "Unexpected character in the JSON input."
        case .invalidType:
            return "The JSON value has an unexpected type."
        case .brokenJSON:
            return "The JSON data is malformed."
        }
    }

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
    case typeMismatch(expectedType: Any.Type, codingPath: CodingPath = .init())
}

@inlinable
@inline(always)
func >> <T>(
    _ body: @autoclosure () throws(JSONError) -> T,
    tag: @autoclosure () -> _DecodingErrorTag,
) throws(DecodingError) -> T {
    do {
        return try body()
    } catch {
        switch tag() {
        case .dataCorrupted(let codingPath):
            throw .dataCorrupted(
                .init(
                    codingPath: codingPath,
                    debugDescription: error.debugDescription,
                    underlyingError: error,
                    location: error.location,
                )
            )

        case .typeMismatch(let expectedType, let codingPath):
            switch error.kind {
            case .invalidType, .brokenJSON, .unexpectedCharacter:
                throw .typeMismatch(
                    expectedType,
                    .init(
                        codingPath: codingPath,
                        debugDescription: error.debugDescription,
                        underlyingError: error,
                        location: error.location,
                    ),
                )

            case .unexpectedEndOfFile:
                throw .dataCorrupted(
                    .init(
                        codingPath: codingPath,
                        debugDescription: error.debugDescription,
                        underlyingError: error,
                        location: error.location,
                    )
                )
            }
        }
    }
}
