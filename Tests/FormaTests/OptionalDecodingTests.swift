import Testing
@testable import FormaCore

@Test
func `orDataCorrupted returns the wrapped value`() throws {
    let value: Int? = 42
    #expect(try value.orDataCorrupted() == 42)
    #expect(
        try value.orDataCorrupted(
            codingPath: [.stringKey("answer")],
            debugDescription: "unused",
        ) == 42
    )
}

@Test
func `orDataCorrupted throws with the default coding path and description`() {
    let value: Int? = nil
    do {
        _ = try value.orDataCorrupted()
        Issue.record("Expected dataCorrupted")
    } catch {
        guard case .dataCorrupted(let context) = error else {
            Issue.record("Expected dataCorrupted, received \(error)")
            return
        }
        #expect(context.codingPath.components.isEmpty)
        #expect(context.debugDescription == "Missing required field")
    }
}

@Test
func `orDataCorrupted throws with the given coding path and debug description`() {
    let value: Int? = nil
    do {
        _ = try value.orDataCorrupted(
            codingPath: [.stringKey("user"), .stringKey("age")],
            debugDescription: "Missing required field \"age\"",
        )
        Issue.record("Expected dataCorrupted")
    } catch {
        guard case .dataCorrupted(let context) = error else {
            Issue.record("Expected dataCorrupted, received \(error)")
            return
        }
        #expect(context.codingPath.components == [.stringKey("user"), .stringKey("age")])
        #expect(context.debugDescription == "Missing required field \"age\"")
    }
}

@Test
func `orDataCorrupted defaults each argument independently`() {
    let value: Int? = nil

    do {
        _ = try value.orDataCorrupted(codingPath: [.index(1)])
        Issue.record("Expected dataCorrupted")
    } catch {
        guard case .dataCorrupted(let context) = error else {
            Issue.record("Expected dataCorrupted, received \(error)")
            return
        }
        #expect(context.codingPath.components == [.index(1)])
        #expect(context.debugDescription == "Missing required field")
    }

    do {
        _ = try value.orDataCorrupted(debugDescription: "custom")
        Issue.record("Expected dataCorrupted")
    } catch {
        guard case .dataCorrupted(let context) = error else {
            Issue.record("Expected dataCorrupted, received \(error)")
            return
        }
        #expect(context.codingPath.components.isEmpty)
        #expect(context.debugDescription == "custom")
    }
}
