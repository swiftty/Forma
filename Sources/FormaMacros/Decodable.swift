import FormaCore

/// Generates a `Decodable` conformance for a structure.
///
/// The generated conformance decodes every stored instance property whose type
/// is explicitly written in the declaration. A nested `CodingKeys` enum is
/// generated unless the type already declares one.
///
/// Structures nested in another type or extension are supported: the macro
/// declares aliases for the property types inside the structure so that they
/// keep resolving in their original lexical scope.
///
/// ```swift
/// @Decodable
/// struct User {
///     let id: Int
///     let name: String
/// }
/// ```
///
/// - Parameters:
///   - keyStrategy: The strategy used for the string values of the generated
///     `CodingKeys` enum. Defaults to `.default`, which uses the property names
///     as-is. Pass `.snakecased` to convert them to snake case.
@attached(member, names: arbitrary)
@attached(extension, conformances: FormaCore::Decodable, names: arbitrary)
public macro Decodable(keyStrategy: CodingKeyStrategy = .default) =
    #externalMacro(
        module: "FormaMacroPlugin",
        type: "DecodableMacro",
    )
