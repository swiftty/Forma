#if SupportJSON
    public import struct Foundation::Data
    public import struct Foundation::Date
    public import class Foundation::DateFormatter
    public import FormaCore

    /// An object that encodes instances of data types as JSON.
    ///
    /// ```swift
    /// let data = try JSONEncoder().encode(user)
    /// ```
    public struct JSONEncoder: ~Copyable, ~Escapable {
        /// The strategies and formatting used when encoding JSON.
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

            /// The formatting strategies available for formatting dates when encoding a date as JSON.
            public enum DateEncodingStrategy: Sendable {

                /// The strategy that uses formatting from the Date structure.
                case deferredToDate

                /// The strategy that encodes dates in terms of seconds since midnight UTC on January 1, 1970.
                case secondsSince1970

                /// The strategy that encodes dates in terms of milliseconds since midnight UTC on January 1, 1970.
                case millisecondsSince1970

                /// The strategy that formats dates according to the ISO 8601 and RFC 3339 standards.
                case iso8601

                /// The strategy that defers formatting settings to a supplied date formatter.
                case formatted(DateFormatter)

                /// The strategy that formats custom dates by calling a user-defined function.
                ///
                /// If the closure fails to encode a value into the given encoder, the encoder will encode an empty automatic container in its place.
                case custom(@Sendable (Date, inout any Encoder & ~Copyable & ~Escapable) throws(EncodingError) -> Void)
            }

            /// The strategies for encoding raw data.
            public enum DataEncodingStrategy: Sendable {

                /// The strategy that encodes data using the encoding specified by the data instance itself.
                case deferredToData

                /// The strategy that encodes data using Base 64 encoding. This is the default strategy.
                case base64

                /// The strategy that encodes data using a user-defined function.
                ///
                /// If the closure fails to encode a value into the given encoder, the encoder will encode an empty automatic container in its place.
                case custom(@Sendable (Data, inout any Encoder & ~Copyable & ~Escapable) throws(EncodingError) -> Void)
            }

            /// The values that determine how to encode a type's coding keys as JSON keys.
            ///
            /// > Note:
            /// > Key encoding strategies other than ``useDefaultKeys`` may have a noticeable performance cost because those strategies may inspect and transform each key.
            public enum KeyEncodingStrategy: Sendable {

                /// Use the keys specified by each type. This is the default strategy.
                case useDefaultKeys

                /// Convert from "camelCaseKeys" to "snake_case_keys" before writing a key to JSON payload.
                ///
                /// Capital characters are determined by testing membership in Unicode General Categories Lu and Lt.
                /// The conversion to lower case uses `Locale.system`, also known as the ICU "root" locale. This means the result is consistent regardless of the current user's locale and language preferences.
                ///
                /// Converting from camel case to snake case:
                /// 1. Splits words at the boundary of lower-case to upper-case
                /// 2. Inserts `_` between words
                /// 3. Lowercases the entire string
                /// 4. Preserves starting and ending `_`.
                ///
                /// For example, `oneTwoThree` becomes `one_two_three`. `_oneTwoThree_` becomes `_one_two_three_`.
                ///
                /// - Note: Using a key encoding strategy has a nominal performance cost, as each string key has to be converted.
                case convertToSnakeCase

                /// Provide a custom conversion to the key in the encoded JSON from the keys specified by the encoded types.
                /// The full path to the current encoding position is provided for context (in case you need to locate this key within the payload). The returned key is used in place of the last component in the coding path before encoding.
                /// If the result of the conversion is a duplicate key, then only one value will be present in the result.
                case custom(@Sendable (CodingPath) -> any CodingKey)
            }

            /// A value that determines the readability, size, and element order of the encoded JSON object.
            ///
            /// Defaults to `[]`.
            public var outputFormatting: OutputFormatting

            /// The strategy used when encoding dates as part of a JSON object.
            ///
            /// Defaults to `.deferredToDate`.
            public var dateEncodingStrategy: DateEncodingStrategy

            /// The strategy that an encoder uses to encode raw data.
            ///
            /// Defaults to `.base64`.
            public var dataEncodingStrategy: DataEncodingStrategy

            /// A value that determines how to encode a type's coding keys as JSON keys.
            ///
            /// Defaults to `.useDefaultKeys`.
            public var keyEncodingStrategy: KeyEncodingStrategy

            public init(
                outputFormatting: OutputFormatting = [],
                dateEncodingStrategy: DateEncodingStrategy = .deferredToDate,
                dataEncodingStrategy: DataEncodingStrategy = .base64,
                keyEncodingStrategy: KeyEncodingStrategy = .useDefaultKeys,
            ) {
                self.outputFormatting = outputFormatting
                self.dateEncodingStrategy = dateEncodingStrategy
                self.dataEncodingStrategy = dataEncodingStrategy
                self.keyEncodingStrategy = keyEncodingStrategy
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
