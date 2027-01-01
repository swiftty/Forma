import Testing
import Foundation
@testable import FormaCore

// Test targets cannot share internal helpers, so this mirrors `withSource`
// and `expectedLocation` from `Tests/FormaTests/ExpectedLocation.swift`.
func withSource<R>(_ string: borrowing String, _ body: (Source) throws -> R) rethrows -> R {
    let bytes = string.utf8Span.span.bytes.withUnsafeBytes { $0 }
    return try body(Source(bytes: bytes, isKnownUTF8: true))
}

private let errorMarker: Character = "↳"

func expectedLocation(markedBy annotated: String) -> ErrorLocation? {
    let marker = String(errorMarker)
    guard let markerRange = annotated.range(of: marker) else {
        return nil
    }

    let input = annotated.replacingOccurrences(of: marker, with: "")
    let cursor = annotated[..<markerRange.lowerBound].utf8.count
    let location = withSource(input) { $0.location(at: .zero.incremented(by: cursor)) }
    return ErrorLocation(line: location.line, column: location.column)
}
