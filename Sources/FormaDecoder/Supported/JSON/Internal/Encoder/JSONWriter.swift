#if SupportJSON
    public import struct Foundation::Data

    /// Appends encoded JSON bytes to an owned buffer.
    ///
    /// The writer is the encoding counterpart of ``JSONReader``: it owns the
    /// output buffer and exposes one writing primitive per JSON value kind.
    /// Containers are responsible for punctuation such as commas and colons.
    ///
    /// The writer is noncopyable because it owns its buffer. ``finish()`` hands
    /// the buffer to `Data` without copying.
    @usableFromInline
    @frozen
    struct JSONWriter: ~Copyable, ~Escapable {
        @usableFromInline
        var buffer: JSONBuffer

        @inlinable
        init(capacity: Int = 64) {
            self.buffer = JSONBuffer(capacity: capacity)
        }

        /// The written bytes as a UTF-8 string.
        @inlinable
        var string: String {
            buffer.string
        }

        /// Returns the written bytes as `Data` and gives up the buffer.
        @inlinable
        consuming func finish() -> Data {
            buffer.finish()
        }
    }
#endif
