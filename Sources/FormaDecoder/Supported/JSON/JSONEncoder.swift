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
        where T: Decodable, T.DecodingContext == Void {
            try withUnsafePointer(to: options) { options throws(EncodingError) in
                fatalError()
            }
        }

        public consuming func encode<T: ~Copyable>(
            _ value: borrowing T,
            with context: inout T.DecodingContext,
        ) throws(EncodingError) -> Data
        where T: Decodable {
            try withUnsafePointer(to: options) { options throws(EncodingError) in
                fatalError()
            }
        }
    }

#endif
