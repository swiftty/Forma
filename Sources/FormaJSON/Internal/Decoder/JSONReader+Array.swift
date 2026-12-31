#if SupportJSON
    public import FormaCore

    extension JSONReader {
        @inlinable
        @inline(always)
        mutating func parseArrayBeginning() throws(JSONError) {
            let ch = try consumeWhitespaceAndPeek()
            guard ch == ._leftBracket else {
                throw .unexpectedCharacter(at: source.location(at: cursor))
            }
            cursor.increment()
        }

        @inlinable
        @inline(always)
        mutating func expectArrayInfix(initial: Bool) throws(JSONError) -> Bool {
            let ch = try consumeWhitespaceAndPeek()
            switch (initial, ch) {
            case (_, ._rightBracket):
                cursor.increment()
                return false

            case (false, ._comma):
                cursor.increment()
                // e.g. `[1, 2,]`
                if try consumeWhitespaceAndPeek() == ._rightBracket {
                    cursor.increment()
                    return false
                }
                return true

            case (true, _):
                return true

            case (false, _):
                throw .unexpectedCharacter(at: source.location(at: cursor))
            }
        }
    }
#endif
