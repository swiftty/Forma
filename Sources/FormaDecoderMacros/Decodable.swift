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
@attached(member, names: arbitrary)
@attached(extension, conformances: FormaDecoder::Decodable, Swift::Decodable, names: arbitrary)
public macro Decodable() =
    #externalMacro(
        module: "FormaDecoderMacroPlugin",
        type: "DecodableMacro",
    )
