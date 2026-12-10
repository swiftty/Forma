#if SupportJSON
    public import struct Foundation::Data
    public import struct Foundation::Date
    public import class Foundation::DateFormatter

    public struct JSONEncoder: ~Copyable, ~Escapable {
        public struct Options: Sendable {
            public init() {}
        }

        public var options: Options

        @_lifetime(immortal)
        public init(options: Options = .init()) {
            self.options = options
        }

        public consuming func encode<T: ~Copyable>(
            _ value: borrowing T
        ) throws(EncodingError) -> Data
        where T: Encodable, T.EncodingContext == Void {
            try withUnsafePointer(to: options) { options throws(EncodingError) in
                var buffer = JSONBuffer()
                try withUnsafeMutablePointer(to: &buffer) { buffer throws(EncodingError) in
                    var context: Void = ()
                    var generator = JSONGenerator(writer: JSONWriter(borrowing: buffer))
                    try generator.encode(value, with: &context)
                }

                return buffer.finish()
            }
        }

        public consuming func encode<T: ~Copyable>(
            _ value: borrowing T,
            with context: inout T.EncodingContext,
        ) throws(EncodingError) -> Data
        where T: Encodable {
            try withUnsafePointer(to: options) { options throws(EncodingError) in
                var buffer = JSONBuffer()
                try withUnsafeMutablePointer(to: &buffer) { buffer throws(EncodingError) in
                    var generator = JSONGenerator(writer: JSONWriter(borrowing: buffer))
                    try generator.encode(value, with: &context)
                }

                return buffer.finish()
            }
        }
    }

#endif
