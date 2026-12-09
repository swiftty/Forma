import Testing
@testable import FormaDecoder
import Foundation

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
}
