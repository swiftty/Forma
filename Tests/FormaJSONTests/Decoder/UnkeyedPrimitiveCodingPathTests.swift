import Foundation
import Testing
@testable import FormaCore
@testable import FormaJSON

private struct UnkeyedIntArray: FormaCore::Decodable {
    let values: [Int]

    private init(values: [Int]) {
        self.values = values
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container()
        var values: [Int] = []
        while let field = try container.nextField() {
            values.append(try container.decodeField(field, as: Int.self))
        }
        self.init(values: values)
    }
}

private struct NestedUnkeyed: FormaCore::Decodable {
    let items: UnkeyedIntArray

    private enum CodingKeys: String, CodingKey {
        case items
    }

    private init(items: UnkeyedIntArray) {
        self.items = items
    }

    init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
        var container = try decoder.container(keyedBy: CodingKeys.self)
        var items: UnkeyedIntArray?
        while let field = try container.nextField() {
            switch field.key {
            case .items:
                items = try container.decodeField(field, as: UnkeyedIntArray.self)
            case nil:
                try container.skipField(field)
            }
        }
        self.init(items: try items.orDataCorrupted())
    }
}

@Test
func `unkeyed primitive error path keeps outer components first`() {
    do {
        _ = try JSONDecoder().decode(NestedUnkeyed.self, from: Data(#"{"items":[1,"text"]}"#.utf8))
        Issue.record("Expected typeMismatch")
    } catch {
        guard case .typeMismatch(_, let context) = (error as DecodingError) else {
            Issue.record("Expected typeMismatch, received \(error)")
            return
        }
        #expect(context.codingPath.components == [.stringKey("items"), .index(1)])
    }
}
