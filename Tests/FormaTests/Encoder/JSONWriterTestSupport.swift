#if SupportJSON
    @testable import FormaCore
    @testable import FormaJSON

    /// Runs `body` with a writer over a buffer owned by this function.
    func withWriter<R>(
        capacity: Int = 64,
        _ body: (inout JSONWriter) throws -> R,
    ) rethrows -> R {
        var buffer = JSONBuffer(capacity: capacity)
        return try withUnsafeMutablePointer(to: &buffer) { buffer in
            var writer = JSONWriter(borrowing: buffer)
            return try body(&writer)
        }
    }

    /// Runs `body` with a generator over a buffer owned by this function.
    func withGenerator<R>(
        capacity: Int = 64,
        options: FormaJSON.JSONEncoder.Options = .init(),
        _ body: (inout JSONGenerator) throws -> R,
    ) rethrows -> R {
        var buffer = JSONBuffer(capacity: capacity)
        return try withUnsafePointer(to: options) { options in
            try withUnsafeMutablePointer(to: &buffer) { buffer in
                var generator = JSONGenerator(writer: JSONWriter(borrowing: buffer), options: options)
                return try body(&generator)
            }
        }
    }
#endif
