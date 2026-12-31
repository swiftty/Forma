#if SupportJSON
    import Testing
    @testable import FormaCore
    @testable import FormaJSON
    import Foundation

    @Suite
    struct JSONWriterTests {

        @Test
        func `test writeNull, writes the null literal`() {
            withWriter { writer in
                writer.writeNull()
                #expect(writer.string == "null")
            }
        }

        @Test
        func `test writeNull, appends to the existing output`() {
            withWriter { writer in
                writer.writeInteger(12 as Int8)
                writer.writeNull()
                writer.writeFloatingPoint(0.5 as Double)
                #expect(writer.string == "12null0.5")
            }
        }

        @Test(arguments: [1, 2, 3, 7])
        private func `test writeNull, grows the buffer`(capacity: Int) {
            withWriter(capacity: capacity) { writer in
                writer.writeNull()
                #expect(writer.string == "null")
            }
        }

        @Test(arguments: [true, false])
        private func `test writeBool, writes the bool literal`(value: Bool) throws {
            let json = withWriter { writer in
                writer.writeBool(value)
                return writer.string
            }
            #expect(json == (value ? "true" : "false"))

            // Whatever the writer produced must parse back as the same value.
            try withReader(json) { reader in
                let parsed = try reader.parseBool()
                let isEOF = reader.source.isEOF(reader.cursor)
                #expect(parsed == value)
                #expect(isEOF)
            }
        }

        @Test
        func `test writeBool, appends to the existing output`() {
            withWriter { writer in
                writer.writeBool(true)
                writer.writeNull()
                writer.writeBool(false)
                #expect(writer.string == "truenullfalse")
            }
        }

        @Test(arguments: [1, 2, 3, 4, 7])
        private func `test writeBool, grows the buffer`(capacity: Int) {
            withWriter(capacity: capacity) { writer in
                writer.writeBool(false)
                #expect(writer.string == "false")
            }
        }

        @Test
        func `test writeArray, writes brackets and commas`() {
            withWriter { writer in
                writer.writeArrayBeginning()
                writer.writeInteger(1 as Int8)
                writer.writeComma()
                writer.writeInteger(2 as Int8)
                writer.writeArrayEnd()
                #expect(writer.string == "[1,2]")
            }
        }

        @Test
        func `test writeObject, writes braces and colon`() {
            withWriter { writer in
                writer.writeObjectBeginning()
                writer.writeString("a")
                writer.writeColon()
                writer.writeInteger(1 as Int8)
                writer.writeObjectEnd()
                #expect(writer.string == "{\"a\":1}")
            }
        }
    }
#endif
