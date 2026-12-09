import Testing
@testable import FormaDecoder
import Foundation

@Suite
struct JSONWriterTests {

    @Test
    func `test writeNull, writes the null literal`() {
        var writer = JSONWriter()
        writer.writeNull()
        #expect(writer.string == "null")
    }

    @Test
    func `test writeNull, appends to the existing output`() {
        var writer = JSONWriter()
        writer.writeInteger(12 as Int8)
        writer.writeNull()
        writer.writeFloatingPoint(0.5 as Double)
        #expect(writer.string == "12null0.5")
    }

    @Test(arguments: [1, 2, 3, 7])
    private func `test writeNull, grows the buffer`(capacity: Int) {
        var writer = JSONWriter(capacity: capacity)
        writer.writeNull()
        #expect(writer.string == "null")
    }

    @Test
    func `test finish, hands the written null bytes to Data`() {
        var writer = JSONWriter()
        writer.writeNull()
        let data = writer.finish()
        #expect(data == Data("null".utf8))
    }

    @Test(arguments: [true, false])
    private func `test writeBool, writes the bool literal`(value: Bool) throws {
        var writer = JSONWriter()
        writer.writeBool(value)
        let json = writer.string
        #expect(json == (value ? "true" : "false"))

        // Whatever the writer produced must parse back as the same value.
        var reader = JSONReader(json)
        let parsed = try reader.parseBool()
        let isEOF = reader.source.isEOF(reader.cursor)
        #expect(parsed == value)
        #expect(isEOF)
    }

    @Test
    func `test writeBool, appends to the existing output`() {
        var writer = JSONWriter()
        writer.writeBool(true)
        writer.writeNull()
        writer.writeBool(false)
        #expect(writer.string == "truenullfalse")
    }

    @Test(arguments: [1, 2, 3, 4, 7])
    private func `test writeBool, grows the buffer`(capacity: Int) {
        var writer = JSONWriter(capacity: capacity)
        writer.writeBool(false)
        #expect(writer.string == "false")
    }

    @Test
    func `test writeArray, writes brackets and commas`() {
        var writer = JSONWriter()
        writer.writeArrayBeginning()
        writer.writeInteger(1 as Int8)
        writer.writeComma()
        writer.writeInteger(2 as Int8)
        writer.writeArrayEnd()
        #expect(writer.string == "[1,2]")
    }

    @Test
    func `test writeObject, writes braces and colon`() {
        var writer = JSONWriter()
        writer.writeObjectBeginning()
        writer.writeString("a")
        writer.writeColon()
        writer.writeInteger(1 as Int8)
        writer.writeObjectEnd()
        #expect(writer.string == "{\"a\":1}")
    }

    @Test
    func `test finish, hands the written bool bytes to Data`() {
        var writer = JSONWriter()
        writer.writeBool(true)
        let data = writer.finish()
        #expect(data == Data("true".utf8))
    }
}
