#if DEBUG
    import Testing
    @testable import FormaCore
    @testable import FormaJSON

    /// Verifies that dropping a container without calling `finish()` traps
    /// via the debug-only `Token` deinit, using Swift Testing exit tests.
    @Suite
    struct JSONContainerFinishTests {
        private enum Keys: String, CodingKey {
            case a
        }

        @Test
        func keyedContainerDroppedWithoutFinishTraps() async {
            await #expect(processExitsWith: .failure) {
                try withGenerator { generator in
                    _ = try generator.container(keyedBy: Keys.self)
                }
            }
        }

        @Test
        func unkeyedContainerDroppedWithoutFinishTraps() async {
            await #expect(processExitsWith: .failure) {
                try withGenerator { generator in
                    _ = try generator.container()
                }
            }
        }
    }
#endif
