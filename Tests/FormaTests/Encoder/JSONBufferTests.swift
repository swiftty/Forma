#if SupportJSON
    import Testing
    @testable import FormaCore
    @testable import FormaJSON
    import Foundation

    private func append(_ text: String, to buffer: inout JSONBuffer) {
        buffer.append(bytes: text.utf8.span.bytes)
    }

    @Suite
    struct JSONBufferTests {

        @Test
        func `test finish, empty output is empty Data`() {
            let buffer = JSONBuffer()
            let data = buffer.finish()
            #expect(data.isEmpty)
        }

        @Test
        func `test finish, data can access when JSONBuffer deallocated`() async throws {
            do {
                var data = Data([1, 2, 3])
                do {
                    let buffer = JSONBuffer()
                    data = buffer.finish()
                    #expect(data.isEmpty)
                }

                #expect(data.isEmpty)
            }
        }

        @Test
        func `test append, writes a single byte`() {
            var buffer = JSONBuffer()
            buffer.append(UInt8(ascii: "a"))
            buffer.append(UInt8(ascii: "b"))
            #expect(buffer.string == "ab")
        }

        @Test
        func `test append bytes, writes the bytes in order`() {
            var buffer = JSONBuffer()
            append("12", to: &buffer)
            append("345", to: &buffer)
            #expect(buffer.string == "12345")
        }

        @Test
        func `test append bytes, empty bytes leave the output unchanged`() {
            var buffer = JSONBuffer()
            append("", to: &buffer)
            #expect(buffer.string.isEmpty)
        }

        @Test(arguments: [1, 2, 3, 7, 63, 64, 65])
        private func `test append bytes, grows the buffer`(capacity: Int) {
            var buffer = JSONBuffer(capacity: capacity)
            append("0123456789", to: &buffer)
            #expect(buffer.string == "0123456789")
        }

        @Test
        func `test append bytes, copies arbitrary bytes`() {
            let bytes: [UInt8] = [0x00, 0x7F, 0xFF]
            var buffer = JSONBuffer()
            buffer.append(bytes: bytes.span.bytes)
            #expect(buffer.finish() == Data(bytes))
        }

        @Test
        func `test subscript, reads and writes bytes`() {
            var buffer = JSONBuffer()
            append("abc", to: &buffer)
            #expect(buffer[0] == UInt8(ascii: "a"))
            buffer[1] = UInt8(ascii: "x")
            #expect(buffer.string == "axc")
        }
    }
#endif
