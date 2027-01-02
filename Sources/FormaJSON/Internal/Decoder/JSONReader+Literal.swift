import FormaCore

extension JSONReader {

    mutating func parseNull() throws(JSONError) {
        let start = cursor

        do throws(JSONError) {
            guard source[scalar: cursor] == ._n else {
                throw .invalidType(at: source.location(at: cursor))
            }
            cursor.increment()
            try consumeExpectedString("ull", from: start)
            return
        } catch {
            cursor = start
            throw error
        }
    }

    @inlinable
    @inline(always)
    mutating func parseBool() throws(JSONError) -> Bool {
        let start = cursor
        let bytes = source.bytes
        if _fastPath(start.value + 4 <= bytes.count),
            bytes[start.value] == ._lowercaseT,
            bytes[start.value + 1] == UInt8(ascii: "r"),
            bytes[start.value + 2] == UInt8(ascii: "u"),
            bytes[start.value + 3] == ._e,
            source.isTokenBoundary(at: start.incremented(by: 4))
        {
            cursor = start.incremented(by: 4)
            return true
        }
        if _fastPath(start.value + 5 <= bytes.count),
            bytes[start.value] == ._f,
            bytes[start.value + 1] == UInt8(ascii: "a"),
            bytes[start.value + 2] == UInt8(ascii: "l"),
            bytes[start.value + 3] == UInt8(ascii: "s"),
            bytes[start.value + 4] == ._e,
            source.isTokenBoundary(at: start.incremented(by: 5))
        {
            cursor = start.incremented(by: 5)
            return false
        }
        return try parseBoolSlow(from: start)
    }

    @usableFromInline
    mutating func parseBoolSlow(from start: Cursor) throws(JSONError) -> Bool {
        do throws(JSONError) {
            guard let scalar = source[scalar: cursor] else {
                throw .brokenJSON(at: source.location(at: cursor))
            }
            switch scalar {
            case ._t:
                cursor.increment(by: scalar.utf8.count)
                try consumeExpectedString("rue", from: start)
                return true

            case ._f:
                cursor.increment(by: scalar.utf8.count)
                try consumeExpectedString("alse", from: start)
                return false

            default:
                break
            }
        } catch {
            cursor = start
            throw error
        }

        throw .invalidType(at: source.location(at: cursor))
    }
}
