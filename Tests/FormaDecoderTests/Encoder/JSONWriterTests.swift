import Testing
@testable import FormaDecoder
import Foundation

private func append(_ text: String, to writer: inout JSONWriter) {
    var string = text
    string.withUTF8 { utf8 in
        writer.append(bytes: RawSpan(_unsafeBytes: UnsafeRawBufferPointer(utf8)))
    }
}

@Suite
struct JSONWriterTests {

    @Test
    func `test finish, empty output is empty Data`() {
        let writer = JSONWriter()
        let data = writer.finish()
        #expect(data.isEmpty)
    }

    @Test
    func `test finish, data can access when JSONWriter deallocated`() async throws {
        do {
            var data = Data([1, 2, 3])
            do {
                let writer = JSONWriter()
                data = writer.finish()
                #expect(data.isEmpty)
            }

            #expect(data.isEmpty)
        }
    }

    @Test
    func `test append bytes, writes the bytes in order`() {
        var writer = JSONWriter()
        append("12", to: &writer)
        append("345", to: &writer)
        #expect(writer.string == "12345")
    }

    @Test
    func `test append bytes, empty bytes leave the output unchanged`() {
        var writer = JSONWriter()
        append("", to: &writer)
        #expect(writer.string.isEmpty)
    }

    @Test(arguments: [1, 2, 3, 7, 63, 64, 65])
    private func `test append bytes, grows the buffer`(capacity: Int) {
        var writer = JSONWriter(capacity: capacity)
        append("0123456789", to: &writer)
        #expect(writer.string == "0123456789")
    }

    @Test
    func `test append bytes, copies arbitrary bytes`() {
        let bytes: [UInt8] = [0x00, 0x7F, 0xFF]
        var writer = JSONWriter()
        bytes.withUnsafeBufferPointer { buffer in
            writer.append(bytes: RawSpan(_unsafeBytes: UnsafeRawBufferPointer(buffer)))
        }
        #expect(writer.finish() == Data(bytes))
    }
}
