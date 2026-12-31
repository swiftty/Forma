extension Optional {
    /// Returns the wrapped value, or throws a data corruption error when the
    /// value is missing.
    @inlinable
    public func orDataCorrupted() throws(DecodingError) -> Wrapped {
        guard let value = self else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: [], debugDescription: "Missing required field")
            )
        }
        return value
    }
}
