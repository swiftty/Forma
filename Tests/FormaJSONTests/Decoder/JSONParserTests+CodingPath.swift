import Testing
@testable import FormaCore
@testable import FormaJSON

private enum CodingPathKey: String, CodingKey {
    case a
    case b
}

private struct CodingPathInner: Decodable {
    var b: Int

    init(b: Int) {
        self.b = b
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: CodingPathKey.self)

        var b: Int?
        while let field = try container.nextField() {
            switch field.key {
            case .b:
                b = try container.decodeField(field, as: Int.self)
            case .a, nil:
                try container.skipField(field)
            }
        }

        self = CodingPathInner(b: try b.orDataCorrupted())
    }
}

private struct CodingPathOuter: Decodable {
    var a: CodingPathInner

    init(a: CodingPathInner) {
        self.a = a
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: CodingPathKey.self)

        var a: CodingPathInner?
        while let field = try container.nextField() {
            switch field.key {
            case .a:
                a = try container.decodeField(field, as: CodingPathInner.self)
            case .b, nil:
                try container.skipField(field)
            }
        }

        self = CodingPathOuter(a: try a.orDataCorrupted())
    }
}

@Test
func `test codingPath includes nested keyed components`() {
    let input = #"{"a": {"b": "value"}}"#
    let options = JSONDecoder.Options()
    withUnsafePointer(to: options) { options in
        withReader(input) { reader in
            withUnsafeMutablePointer(to: &reader) { pointer in
                var parser = JSONParser(reader: pointer, options: options)
                do throws(DecodingError) {
                    _ = try parser.decode(CodingPathOuter.self)
                    Issue.record("Expected decoding to fail")
                } catch {
                    #expect(error.codingPath.components == [.stringKey("a"), .stringKey("b")])
                }
            }
        }
    }
}

@Test
func `test codingPath includes unkeyed index`() {
    let input = #"[1, "value"]"#
    let options = JSONDecoder.Options()
    withUnsafePointer(to: options) { options in
        withReader(input) { reader in
            withUnsafeMutablePointer(to: &reader) { pointer in
                var parser = JSONParser(reader: pointer, options: options)
                do throws(DecodingError) {
                    _ = try parser.decode([Int].self)
                    Issue.record("Expected decoding to fail")
                } catch {
                    #expect(error.codingPath.components == [.index(1)])
                }
            }
        }
    }
}

@Test
func `test codingPath includes dictionary key`() {
    let input = #"{"a": "value"}"#
    let options = JSONDecoder.Options()
    withUnsafePointer(to: options) { options in
        withReader(input) { reader in
            withUnsafeMutablePointer(to: &reader) { pointer in
                var parser = JSONParser(reader: pointer, options: options)
                do throws(DecodingError) {
                    _ = try parser.decode([String: Int].self)
                    Issue.record("Expected decoding to fail")
                } catch {
                    #expect(error.codingPath.components == [.stringKey("a")])
                }
            }
        }
    }
}

@Test
func `test codingPath includes integer dictionary key`() {
    let input = #"{"1": "value"}"#
    let options = JSONDecoder.Options()
    withUnsafePointer(to: options) { options in
        withReader(input) { reader in
            withUnsafeMutablePointer(to: &reader) { pointer in
                var parser = JSONParser(reader: pointer, options: options)
                do throws(DecodingError) {
                    _ = try parser.decode([Int: Int].self)
                    Issue.record("Expected decoding to fail")
                } catch {
                    #expect(error.codingPath.components == [.intKey(1)])
                }
            }
        }
    }
}
