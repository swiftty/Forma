#if SupportJSON
    public import struct Foundation::Data
    public import struct Foundation::Date
    public import class Foundation::DateFormatter

    public struct JSONEncoder: ~Copyable, ~Escapable {
        public struct Options: Sendable {
            /// The output formatting options that determine the readability, size, and element order of an encoded JSON object.
            public struct OutputFormatting: OptionSet, Sendable {

                /// The format's default value.
                public let rawValue: UInt

                /// Creates an OutputFormatting value with the given raw value.
                public init(rawValue: UInt) {
                    self.rawValue = rawValue
                }

                /// The output formatting option that uses ample white space and indentation to make output easy to read.
                public static let prettyPrinted: OutputFormatting = .init(rawValue: 1 << 0)

                /// The output formatting option that sorts keys in lexicographic order.
                public static let sortedKeys: OutputFormatting = .init(rawValue: 1 << 1)

                /// The output formatting option specifies that the output doesn't prefix slash characters with escape characters.
                ///
                /// By default slashes get escaped ("/" -> "\/", "http://apple.com/" -> "http:\/\/apple.com\/")
                /// for security reasons, allowing outputted JSON to be safely embedded within HTML/XML.
                /// In contexts where this escaping is unnecessary, the JSON is known to not be embedded,
                /// or is intended only for display, this option avoids this escaping.
                public static let withoutEscapingSlashes: OutputFormatting = .init(rawValue: 1 << 3)
            }

            /// A value that determines the readability, size, and element order of the encoded JSON object.
            ///
            /// Defaults to `[]`.
            public var outputFormatting: OutputFormatting

            public init(outputFormatting: OutputFormatting = []) {
                self.outputFormatting = outputFormatting
            }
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
                    var generator = JSONGenerator(writer: JSONWriter(borrowing: buffer), options: options)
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
                    var generator = JSONGenerator(writer: JSONWriter(borrowing: buffer), options: options)
                    try generator.encode(value, with: &context)
                }

                return buffer.finish()
            }
        }
    }

#endif
