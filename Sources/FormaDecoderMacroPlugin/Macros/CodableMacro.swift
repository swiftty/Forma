import SwiftSyntax
import SwiftSyntaxMacros
import SwiftDiagnostics

struct CodableMacro: MemberMacro, ExtensionMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext,
    ) throws -> [DeclSyntax] {
        try DecodableMacro.expansion(
            of: node,
            providingMembersOf: declaration,
            conformingTo: protocols,
            in: context,
        )
    }

    static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext,
    ) throws -> [ExtensionDeclSyntax] {
        guard declaration.is(StructDeclSyntax.self) else {
            context.diagnose(
                Diagnostic(
                    node: Syntax(declaration),
                    message: CodableMacroDiagnostic.requiresStruct,
                )
            )
            return []
        }

        var extensions: [ExtensionDeclSyntax] = []
        extensions.append(
            contentsOf: try DecodableMacro.expansion(
                of: node,
                attachedTo: declaration,
                providingExtensionsOf: type,
                conformingTo: protocols,
                in: context,
            )
        )
        extensions.append(
            contentsOf: try EncodableMacro.expansion(
                of: node,
                attachedTo: declaration,
                providingExtensionsOf: type,
                conformingTo: protocols,
                in: context,
            )
        )
        return extensions
    }
}

// MARK: - Diagnostics

private struct CodableMacroDiagnostic: DiagnosticMessage {
    let message: String
    let diagnosticID: MessageID
    let severity: DiagnosticSeverity

    private init(
        message: String,
        id: String,
        severity: DiagnosticSeverity = .error,
    ) {
        self.message = message
        self.diagnosticID = MessageID(domain: "FormaDecoderMacros", id: id)
        self.severity = severity
    }

    static let requiresStruct = Self(
        message: "@Codable can only be applied to a structure.",
        id: "requires-struct",
    )
}
