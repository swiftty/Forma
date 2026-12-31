#if SupportJSON
    public import FormaCore

    /// A heap-allocated worklist of deferred decodes.
    ///
    /// It lives in the parser's session so every nested decode shares it, and it
    /// is drained by the outermost ``JSONDecoder`` call.
    @usableFromInline
    final class DeferredDriver {
        @usableFromInline
        var pending: [() throws -> Void] = []

        @usableFromInline
        init() {}

        @usableFromInline
        func run() throws(DecodingError) {
            while let work = pending.popLast() {
                do {
                    try work()
                } catch let error as DecodingError {
                    throw error
                } catch {
                    throw .dataCorrupted(
                        .init(
                            codingPath: .init(),
                            debugDescription: "\(error)",
                            underlyingError: error,
                        )
                    )
                }
            }
        }
    }

    extension JSONParser: DeferredDecoding {
        package func captureDeferred<Value: Decodable>(
            _ type: Value.Type,
            completion: @escaping (Value) -> Void,
        ) throws(DecodingError) -> Bool
        where Value.DecodingContext == Void {
            let session = self.session
            let driver: DeferredDriver
            if let existing = session.deferredDriver {
                driver = existing
            } else {
                driver = DeferredDriver()
                session.deferredDriver = driver
            }

            var reader = self.reader
            let start: Cursor
            do {
                _ = try reader.consumeWhitespaceAndPeek()
                start = reader.cursor
                try reader.skipValue()
            } catch {
                throw .dataCorrupted(
                    .init(
                        codingPath: session.codingPath,
                        debugDescription: error.debugDescription,
                        underlyingError: error,
                        location: error.location,
                    )
                )
            }
            let end = reader.cursor
            session.reader.pointee = reader

            let source = reader.source.extracting(unchecked: start..<end)
            let options = session.options.pointee
            let codingPath = session.codingPath
            driver.pending.append { [unowned driver] in
                try Self.resolveDeferred(
                    Value.self,
                    source: source,
                    options: options,
                    codingPath: codingPath,
                    driver: driver,
                    completion: completion,
                )
            }
            return true
        }

        private static func resolveDeferred<Value: Decodable>(
            _ type: Value.Type,
            source: Source,
            options: JSONDecoder.Options,
            codingPath: CodingPath,
            driver: DeferredDriver,
            completion: @escaping (Value) -> Void,
        ) throws(DecodingError)
        where Value.DecodingContext == Void {
            var reader = JSONReader(source: source, cursor: .zero)
            try withUnsafeMutablePointer(to: &reader) { reader throws(DecodingError) in
                try withUnsafePointer(to: options) { options throws(DecodingError) in
                    var parser = JSONParser(reader: reader, options: options)
                    parser.session.deferredDriver = driver
                    parser.session.codingPath = codingPath
                    var context: Void = ()
                    let value = try Value.init(from: &parser, context: &context)
                    completion(value)
                }
            }
        }
    }
#endif
