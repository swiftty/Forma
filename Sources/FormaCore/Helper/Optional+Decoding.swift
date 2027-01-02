extension Optional {
    /// Returns the wrapped value, or throws a data corruption error when the
    /// value is missing.
    ///
    /// - Parameters:
    ///   - codingPath: The path to the missing value, reported in the error.
    ///     Defaults to an empty path.
    ///   - debugDescription: The description reported in the error. Defaults
    ///     to `"Missing required field"`.
    @inlinable
    public func orDataCorrupted(
        codingPath: CodingPath = [],
        debugDescription: String = "Missing required field",
    ) throws(DecodingError) -> Wrapped {
        guard let value = self else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: codingPath, debugDescription: debugDescription)
            )
        }
        return value
    }
}
