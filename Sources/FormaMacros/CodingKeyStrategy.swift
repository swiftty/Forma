/// The strategy used for the string values of the `CodingKeys` enum generated
/// by the `@Decodable`, `@Encodable` and `@Codable` macros.
///
/// ```swift
/// @Codable(keyStrategy: .snakecased)
/// struct User {
///     let userName: String
/// }
/// // CodingKeys.userName.stringValue == "user_name"
/// ```
public enum CodingKeyStrategy: Sendable {
    /// Uses the property name as-is. This is the default.
    case `default`

    /// Converts the property name from lower camel case to lower snake case.
    ///
    /// Leading and trailing underscores are preserved, and every uppercase
    /// letter is lowercased and prefixed with an underscore, matching
    /// `JSONEncoder.Options.KeyEncodingStrategy.convertToSnakeCase`.
    case snakecased
}
