#if SupportJSON
    import Testing
    @testable import FormaCore
    @testable import FormaJSON

    /// Runs `body` while the UTF-8 bytes of `string` are valid.
    ///
    /// `JSONReader` is `Escapable` and does not keep its source alive, so the
    /// reader must not outlive the string it was created from.
    func withReader<R, E: Error>(
        _ string: borrowing String,
        _ body: (inout JSONReader) throws(E) -> R,
    ) throws(E) -> R {
        try string.utf8Span.span.bytes.withUnsafeBytes { bytes throws(E) in
            var reader = JSONReader(source: Source(bytes: bytes, isKnownUTF8: true), cursor: .zero)
            return try body(&reader)
        }
    }

    @Test
    func `test consumeWhitespace, empty contents throws JSONError`() async throws {
        let input = """
                
                
            """

        _ = withReader(input) { reader in
            #expect(throws: JSONError.self) {
                try reader.consumeWhitespaceAndPeek()
            }
        }
    }

    @Test
    func `test consumeWhitespace, peek receives first non whitespace character`() async throws {
        let input = """
              \t\n {
             
              }
            """

        try withReader(input) { reader in
            let found = try reader.consumeWhitespaceAndPeek()
            #expect(found == "{")
        }
    }

    @Test
    func `test consumeWhitespace, skips line and block comments`() async throws {
        let input = """
              /* block comment */ // line comment
              \t {

              }
            """

        try withReader(input) { reader in
            let found = try reader.consumeWhitespaceAndPeek()
            #expect(found == "{")
        }
    }

    @Test
    func `test consumeWhitespace, unterminated block comment throws JSONError`() async throws {
        let input = "/* comment"

        _ = withReader(input) { reader in
            #expect(throws: JSONError.self) {
                try reader.consumeWhitespaceAndPeek()
            }
        }
    }

    @Test
    func `test consumeWhitespace, skips every JSON5 whitespace character`() async throws {
        let whitespace =
            " \t\n\r\u{000B}\u{000C}"
            + "\u{00A0}\u{1680}\u{2000}\u{2001}\u{2002}\u{2003}\u{2004}"
            + "\u{2005}\u{2006}\u{2007}\u{2008}\u{2009}\u{200A}"
            + "\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}"

        let input = whitespace + "1"
        try withReader(input) { reader in
            let found = try reader.consumeWhitespaceAndPeek()
            #expect(found == "1")
            #expect(reader.cursor == Cursor.zero.incremented(by: whitespace.utf8.count))
        }
    }

    @Test(arguments: ["\u{2028}", "\u{2029}"])
    func `test consumeWhitespace, line comment ends at JSON5 line terminator`(
        _ lineTerminator: String
    ) async throws {
        let input = "// comment" + lineTerminator + "1"
        try withReader(input) { reader in
            let found = try reader.consumeWhitespaceAndPeek()
            #expect(found == "1")
        }
    }
#endif
