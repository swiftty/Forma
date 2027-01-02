#if DEBUG
    import Foundation
    import Testing
    @testable import FormaCore
    @testable import FormaJSON

    private enum DroppedFieldKey: String, CodingKey {
        case a
    }

    /// Drops the first keyed field without passing it to `skipField` or
    /// `decodeField`, which must trap via the debug-only `Token` deinit.
    private struct KeyedFieldDropped: Decodable {
        init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
            var container = try decoder.container(keyedBy: DroppedFieldKey.self)
            _ = try container.nextField()
        }
    }

    /// Drops the first unkeyed field without passing it to `skipField` or
    /// `decodeField`, which must trap via the debug-only `Token` deinit.
    private struct UnkeyedFieldDropped: Decodable {
        init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
            var container = try decoder.container()
            _ = try container.nextField()
        }
    }

    /// Verifies that dropping a decoding field without consuming it traps,
    /// using Swift Testing exit tests.
    @Suite
    struct DecodingFieldTokenTests {
        @Test
        func keyedFieldDroppedWithoutConsumptionTraps() async {
            await #expect(processExitsWith: .failure) {
                _ = try JSONDecoder().decode(
                    KeyedFieldDropped.self,
                    from: Data(#"{"a": 1}"#.utf8),
                )
            }
        }

        @Test
        func unkeyedFieldDroppedWithoutConsumptionTraps() async {
            await #expect(processExitsWith: .failure) {
                _ = try JSONDecoder().decode(
                    UnkeyedFieldDropped.self,
                    from: Data("[1]".utf8),
                )
            }
        }
    }
#endif
