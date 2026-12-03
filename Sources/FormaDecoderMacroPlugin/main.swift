import SwiftSyntaxMacros
import SwiftCompilerPlugin

@main
struct FormaDecoderMacrosPlugin: CompilerPlugin {
    var providingMacros: [any Macro.Type] = [
        DecodableMacro.self
    ]
}
