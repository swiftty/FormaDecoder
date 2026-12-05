/// Generates a `Decodable` conformance for a structure.
///
/// The generated conformance decodes every stored instance property whose type
/// is explicitly written in the declaration. A nested `CodingKeys` enum is
/// generated unless the type already declares one.
///
/// ```swift
/// @Decodable
/// struct User {
///     let id: Int
///     let name: String
/// }
/// ```
@attached(extension, conformances: FormaDecoder::Decodable, Swift::Decodable, names: arbitrary)
public macro Decodable() =
    #externalMacro(
        module: "FormaDecoderMacroPlugin",
        type: "DecodableMacro",
    )
