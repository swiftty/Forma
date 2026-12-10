import SwiftSyntaxMacros
import SwiftCompilerPlugin

@main
struct FormaMacrosPlugin: CompilerPlugin {
    var providingMacros: [any Macro.Type] = [
        DecodableMacro.self,
        EncodableMacro.self,
        CodableMacro.self,
    ]
}
