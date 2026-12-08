import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros
import SwiftDiagnostics

struct DecodableMacro: MemberMacro, ExtensionMacro {
    // MARK: - Member expansion

    /// Declares aliases for the property types inside the structure itself.
    ///
    /// The conformance extension is generated on the fully qualified type
    /// (e.g. `Parent.Child`). Swift resolves unqualified names in such an
    /// extension against the extended type only, so sibling nested types of the
    /// parent (e.g. `Parent.Other`) are not in scope there. Aliases declared as
    /// members of the structure keep the original lexical scope, and the
    /// extension refers to them instead of the raw type syntax.
    static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext,
    ) throws -> [DeclSyntax] {
        guard let structDecl = declaration.as(StructDeclSyntax.self),
            !structDecl.hasManualDecodableConformance,
            !structDecl.hasDecodableInitializer,
            isNested(structDecl, in: context)
        else {
            return []
        }

        let aliases = storedProperties(of: structDecl, in: context, diagnose: false)
            .filter { $0.isOptional != nil }
        return aliases.map { property in
            DeclSyntax(
                stringLiteral: "private typealias \(property.typeAliasName) = \(property.type)"
            )
        }
    }

    // MARK: - Extension expansion

    static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext,
    ) throws -> [ExtensionDeclSyntax] {
        guard let structDecl = declaration.as(StructDeclSyntax.self) else {
            context.diagnose(
                Diagnostic(
                    node: Syntax(declaration),
                    message: DecodableMacroDiagnostic.requiresStruct,
                )
            )
            return []
        }

        // A manual conformance already provides everything the macro would add.
        guard !structDecl.hasManualDecodableConformance else {
            return []
        }

        let properties = storedProperties(of: structDecl, in: context)
        let hasCodingKeys = structDecl.memberBlock.members.contains { member in
            member.decl.declaresType(named: "CodingKeys")
        }
        let hasInitializer = structDecl.hasDecodableInitializer
        let typeAliasesProperties = isNested(structDecl, in: context)

        let accessLevel = accessLevel(of: structDecl)
        var members: [String] = []

        if !hasInitializer {
            members.append(
                initializerSource(
                    accessLevel: accessLevel,
                    properties: properties,
                    typeAliasesProperties: typeAliasesProperties,
                    in: context,
                )
            )
        }

        if !hasCodingKeys {
            members.append(
                codingKeysSource(properties: properties)
            )
        }

        if !hasInitializer,
            let inferredFieldTypes = inferredFieldTypesSource(properties: properties)
        {
            members.append(inferredFieldTypes)
        }

        let memberSource =
            members
            .joined(separator: "\n\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.isEmpty ? "" : "    \($0)" }
            .joined(separator: "\n")
        let source = """
            extension \(type.trimmedDescription): FormaDecoder::Decodable {
            \(memberSource)
            }
            """

        return [DeclSyntax(stringLiteral: source).cast(ExtensionDeclSyntax.self)]
    }
}

// MARK: - Properties

private struct StoredProperty {
    let name: String
    let storageName: String
    let type: String
    /// The initializer expression used to infer `type` when the declaration
    /// omits a type annotation.
    let inferredDefault: String?
    /// Whether the declared type is syntactically optional. `nil` when the
    /// type was inferred from a default value.
    let isOptional: Bool?

    /// Name of the alias the macro declares inside the structure for `type`.
    var typeAliasName: String { "_$\(name)Type" }

    /// The type name to use in the generated extension.
    ///
    /// For nested structures the extension cannot resolve the original
    /// lexical scope, so property types are referenced through the aliases
    /// declared by the member expansion.
    func reference(typeAliasesProperties: Bool) -> String {
        guard typeAliasesProperties, isOptional != nil else {
            return type
        }
        return typeAliasName
    }
}

private extension DecodableMacro {
    static func storedProperties(
        of declaration: StructDeclSyntax,
        in context: some MacroExpansionContext,
        diagnose: Bool = true,
    ) -> [StoredProperty] {
        var properties: [StoredProperty] = []

        for member in declaration.memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self),
                !variable.isStatic
            else {
                continue
            }

            for binding in variable.bindings {
                guard let identifier = binding.pattern.as(IdentifierPatternSyntax.self) else {
                    if diagnose {
                        context.diagnose(
                            Diagnostic(
                                node: Syntax(binding.pattern),
                                message: DecodableMacroDiagnostic.unsupportedPropertyPattern,
                            )
                        )
                    }
                    continue
                }

                guard binding.isStoredProperty else {
                    continue
                }

                let name = identifier.identifier.trimmedDescription
                let typeSource: String
                let inferredDefault: String?
                let isOptional: Bool?

                if let type = binding.typeAnnotation?.type {
                    if let nonDecodableType = type.firstNonDecodableType {
                        if diagnose {
                            context.diagnose(
                                Diagnostic(
                                    node: Syntax(nonDecodableType),
                                    message: DecodableMacroDiagnostic.nonDecodableProperty(
                                        name: identifier.identifier.text,
                                        type: nonDecodableType.trimmedDescription,
                                    ),
                                )
                            )
                        }
                        continue
                    }

                    typeSource = type.trimmedDescription
                    inferredDefault = nil
                    isOptional = type.isOptionalType
                } else {
                    guard let initializer = binding.initializer else {
                        if diagnose {
                            context.diagnose(
                                Diagnostic(
                                    node: Syntax(binding.pattern),
                                    message: DecodableMacroDiagnostic.missingPropertyType(
                                        identifier.identifier.text
                                    ),
                                )
                            )
                        }
                        continue
                    }

                    typeSource = "_$FieldWitness._$\(name)"
                    inferredDefault = initializer.value.trimmedDescription
                    isOptional = nil
                }

                properties.append(
                    StoredProperty(
                        name: name,
                        storageName: "_$\(name)",
                        type: typeSource,
                        inferredDefault: inferredDefault,
                        isOptional: isOptional,
                    )
                )
            }
        }

        return properties
    }

    static func initializerSource(
        accessLevel: String,
        properties: [StoredProperty],
        typeAliasesProperties: Bool,
        in context: some MacroExpansionContext,
    ) -> String {
        var lines: [String] = [
            "\(accessLevel)init(",
            "    from decoder: inout some FormaDecoder::Decoder & ~Escapable,",
            "    context: inout DecodingContext",
            ") throws(FormaDecoder::DecodingError) {",
        ]

        guard !properties.isEmpty else {
            lines.append("}")
            return lines.joined(separator: "\n")
        }

        // A single captured variable keeps the escaping property decoder to
        // one heap box instead of one per property.
        let rawStorageName = context.makeUniqueName("PropertyStorage").text
        let storageName = rawStorageName.hasPrefix("$") ? "_\(rawStorageName.dropFirst())" : rawStorageName
        lines.append("    var _storage = \(storageName)()")

        // One homogeneous decoder handles every property. The keyed container
        // records the matched key in the coding path before invoking it, and
        // the switch below decodes the property with its concrete type. This
        // keeps the pack itself trivial (every element decodes `Void`).
        lines.append(contentsOf: [
            "    let _propertyDecoder = FormaDecoder::ContainerValueDecoder<Void, DecodingContext>.decode {",
            "        decoder, context throws(FormaDecoder::DecodingError) in",
            "        let key: CodingKeys?",
            "        switch decoder.codingPath.components.last {",
            "        case .some(.stringKey(let value)): key = CodingKeys(stringValue: value)",
            "        case .some(.intKey(let value)): key = CodingKeys(intValue: value)",
            "        case .some(.index), .none: key = nil",
            "        }",
            "        guard let key else { return }",
            "        switch key {",
        ])
        let decodeHelperName = "\(storageName)Helpers"
        for property in properties {
            lines.append(
                "        case .\(property.name): _storage.\(property.storageName) = try Self.\(decodeHelperName).decode(&decoder, \(property.reference(typeAliasesProperties: typeAliasesProperties)).self, context: &context)"
            )
        }
        lines.append(contentsOf: [
            "        }",
            "    }",
            "    _ = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in",
            "        try container.decode(",
            "            with: &context,",
            "            to: { (_: Void) in () },",
            "            (",
            "                (.\(properties[0].name), _propertyDecoder),",
            "            ),",
            "        )",
            "    }",
        ])

        for property in properties {
            switch property.isOptional {
            case .some(true):
                lines.append("    self.\(property.name) = _storage.\(property.storageName) ?? nil")

            case .some(false):
                lines.append(contentsOf: [
                    "    guard let \(property.storageName) = _storage.\(property.storageName) else {",
                    "        throw FormaDecoder::DecodingError.dataCorrupted(",
                    "            at: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.\(property.name).stringValue)]),",
                    "            debugDescription: \"Expected a value for key \\(CodingKeys.\(property.name).stringValue), but the key was not found.\",",
                    "        )",
                    "    }",
                    "    self.\(property.name) = \(property.storageName)",
                ])

            case .none:
                lines.append(contentsOf: [
                    "    if let \(property.storageName) = _storage.\(property.storageName) {",
                    "        self.\(property.name) = \(property.storageName)",
                    "    } else if let \(property.storageName) = (Swift.Optional<Any>.none as Any) as? \(property.reference(typeAliasesProperties: typeAliasesProperties)) {",
                    "        self.\(property.name) = \(property.storageName)",
                    "    } else {",
                    "        throw FormaDecoder::DecodingError.dataCorrupted(",
                    "            at: FormaDecoder::CodingPath(components: [.stringKey(CodingKeys.\(property.name).stringValue)]),",
                    "            debugDescription: \"Expected a value for key \\(CodingKeys.\(property.name).stringValue), but the key was not found.\",",
                    "        )",
                    "    }",
                ])
            }
        }

        lines.append("}")

        lines.append("")
        lines.append("private enum \(decodeHelperName) {")
        lines.append("    static func decode<T: FormaDecoder::Decodable, Context: ~Copyable & ~Escapable>(")
        lines.append("        _ decoder: inout any FormaDecoder::Decoder & ~Escapable,")
        lines.append("        _ type: T.Type,")
        lines.append("        context: inout Context")
        lines.append("    ) throws(FormaDecoder::DecodingError) -> T where T.DecodingContext == Context {")
        lines.append("        try decoder.decode(T.self, with: &context)")
        lines.append("    }")
        lines.append("    @_disfavoredOverload")
        lines.append("    static func decode<T: FormaDecoder::Decodable, Context: ~Copyable & ~Escapable>(")
        lines.append("        _ decoder: inout any FormaDecoder::Decoder & ~Escapable,")
        lines.append("        _ type: T.Type,")
        lines.append("        context: inout Context")
        lines.append("    ) throws(FormaDecoder::DecodingError) -> T where T.DecodingContext == Void {")
        lines.append("        try decoder.decode(T.self)")
        lines.append("    }")
        lines.append("}")

        lines.append("")
        lines.append("private struct \(storageName) {")
        for property in properties {
            lines.append(
                "    var \(property.storageName): \(property.reference(typeAliasesProperties: typeAliasesProperties))?"
            )
        }
        lines.append("}")

        return lines.joined(separator: "\n")
    }

    static func codingKeysSource(properties: [StoredProperty]) -> String {
        if properties.isEmpty {
            return "private enum CodingKeys: CodingKey {}"
        } else {
            var lines = ["private enum CodingKeys: String, CodingKey {"]
            lines.append(contentsOf: properties.map { "    case \($0.name)" })
            lines.append("}")
            return lines.joined(separator: "\n")
        }
    }

    static func inferredFieldTypesSource(
        properties: [StoredProperty]
    ) -> String? {
        let inferred = properties.filter { $0.inferredDefault != nil }
        guard !inferred.isEmpty else {
            return nil
        }

        var lines: [String] = ["private protocol _$FieldTypes {"]
        for property in inferred {
            lines.append("    associatedtype _$\(property.name)")
            lines.append("    static var _$\(property.name)Default: _$\(property.name) { get }")
        }
        lines.append("}")
        lines.append("")
        lines.append("private enum _$FieldWitness: _$FieldTypes {")
        for property in inferred {
            lines.append("    static let _$\(property.name)Default = \(property.inferredDefault!)")
        }
        lines.append("}")
        return lines.joined(separator: "\n")
    }
}

// MARK: - Helpers

private extension DeclSyntax {
    func declaresType(named name: String) -> Bool {
        if let enumDecl = self.as(EnumDeclSyntax.self) {
            return enumDecl.name.text == name
        }
        if let structDecl = self.as(StructDeclSyntax.self) {
            return structDecl.name.text == name
        }
        if let classDecl = self.as(ClassDeclSyntax.self) {
            return classDecl.name.text == name
        }
        if let typeAlias = self.as(TypeAliasDeclSyntax.self) {
            return typeAlias.name.text == name
        }
        return false
    }
}

private extension StructDeclSyntax {
    var inheritedTypeNames: [String] {
        inheritanceClause?.inheritedTypes.map(\.type.trimmedDescription) ?? []
    }

    /// A manual conformance already provides everything the macro would add.
    var hasManualDecodableConformance: Bool {
        inheritedTypeNames.contains(where: isDecodableTypeName)
    }

    /// Whether the structure already declares an initializer the macro would
    /// generate.
    var hasDecodableInitializer: Bool {
        memberBlock.members.contains { member in
            guard let initializer = member.decl.as(InitializerDeclSyntax.self) else {
                return false
            }

            let labels = initializer.signature.parameterClause.parameters.map {
                $0.firstName.text
            }
            guard labels.count == 2, labels[0] == "from" else {
                return false
            }
            return labels[1] == "context" || labels[1] == "with"
        }
    }
}

/// Whether the declaration is nested inside another type or extension.
///
/// Extensions generated for nested types don't inherit the enclosing type's
/// lexical scope, so the macro has to take extra care of name resolution.
private func isNested(
    _ declaration: StructDeclSyntax,
    in context: some MacroExpansionContext,
) -> Bool {
    let enclosingNames = context.lexicalContext.compactMap(enclosingTypeName(of:))
    // The context may or may not include the declaration being expanded, so
    // any enclosing name other than the declaration's own means nesting, and
    // more than one entry means at least one enclosing declaration.
    return enclosingNames.count >= 2
        || enclosingNames.contains { $0 != declaration.name.text }
}

private func enclosingTypeName(of syntax: Syntax) -> String? {
    if let extensionDecl = syntax.as(ExtensionDeclSyntax.self) {
        return extensionDecl.extendedType.trimmedDescription
    }
    if let structDecl = syntax.as(StructDeclSyntax.self) {
        return structDecl.name.text
    }
    if let enumDecl = syntax.as(EnumDeclSyntax.self) {
        return enumDecl.name.text
    }
    if let classDecl = syntax.as(ClassDeclSyntax.self) {
        return classDecl.name.text
    }
    if let actorDecl = syntax.as(ActorDeclSyntax.self) {
        return actorDecl.name.text
    }
    if let protocolDecl = syntax.as(ProtocolDeclSyntax.self) {
        return protocolDecl.name.text
    }
    return nil
}

private extension TypeSyntax {
    /// Whether this is syntactically an optional (or implicitly unwrapped optional) type.
    var isOptionalType: Bool {
        if self.is(OptionalTypeSyntax.self) || self.is(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            return true
        }
        if let attributed = self.as(AttributedTypeSyntax.self) {
            return attributed.baseType.isOptionalType
        }
        if let tuple = self.as(TupleTypeSyntax.self),
            tuple.elements.count == 1,
            let element = tuple.elements.first,
            element.firstName == nil,
            element.secondName == nil
        {
            return element.type.isOptionalType
        }
        return false
    }

    /// Finds a syntactically obvious non-`Decodable` type.
    ///
    /// The macro cannot resolve user-defined conformances, so this only reports
    /// types that can never be decoded: function types, tuples and metatypes.
    /// Containers are inspected recursively because their element types must
    /// also be `Decodable`.
    var firstNonDecodableType: TypeSyntax? {
        if self.is(FunctionTypeSyntax.self) || self.is(MetatypeTypeSyntax.self) {
            return self
        }

        if let tuple = self.as(TupleTypeSyntax.self) {
            // A single unlabeled element is just a parenthesized type.
            guard tuple.elements.count == 1,
                let element = tuple.elements.first,
                element.firstName == nil,
                element.secondName == nil
            else {
                return self
            }
            return element.type.firstNonDecodableType
        }

        if let optional = self.as(OptionalTypeSyntax.self) {
            return optional.wrappedType.firstNonDecodableType
        }
        if let optional = self.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            return optional.wrappedType.firstNonDecodableType
        }
        if let array = self.as(ArrayTypeSyntax.self) {
            return array.element.firstNonDecodableType
        }
        if let dictionary = self.as(DictionaryTypeSyntax.self) {
            return dictionary.value.firstNonDecodableType
        }
        if let attributed = self.as(AttributedTypeSyntax.self) {
            return attributed.baseType.firstNonDecodableType
        }
        if let composition = self.as(CompositionTypeSyntax.self) {
            for element in composition.elements {
                if let nonDecodable = element.type.firstNonDecodableType {
                    return nonDecodable
                }
            }
        }

        return nil
    }
}

private extension VariableDeclSyntax {
    var isStatic: Bool {
        modifiers.contains { modifier in
            let name = modifier.name.text
            return name == "static" || name == "class"
        }
    }
}

private extension PatternBindingSyntax {
    /// `willSet` and `didSet` observers keep a property stored, while a getter
    /// (or an implicit getter with no accessor list) makes it computed.
    var isStoredProperty: Bool {
        guard let accessorBlock else {
            return true
        }

        switch accessorBlock.accessors {
        case .getter:
            return false

        case .accessors(let accessors):
            return accessors.allSatisfy { accessor in
                let name = accessor.accessorSpecifier.text
                return name == "willSet" || name == "didSet"
            }
        }
    }
}

private func isDecodableTypeName(_ name: String) -> Bool {
    name == "Decodable" || name == "FormaDecoder.Decodable" || name == "FormaDecoder::Decodable"
}

private func accessLevel(of declaration: StructDeclSyntax) -> String {
    for modifier in declaration.modifiers {
        switch modifier.name.text {
        case "public", "open":
            return "public "
        case "package":
            return "package "
        default:
            continue
        }
    }
    return ""
}

// MARK: - Diagnostics

private struct DecodableMacroDiagnostic: DiagnosticMessage {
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
        message: "@Decodable can only be applied to a structure.",
        id: "requires-struct",
    )

    static let unsupportedPropertyPattern = Self(
        message: "@Decodable cannot decode tuple or destructuring property patterns.",
        id: "unsupported-property-pattern",
    )

    static func missingPropertyType(_ name: String) -> Self {
        Self(
            message: "@Decodable requires an explicit type annotation for property '\(name)'.",
            id: "missing-property-type",
        )
    }

    static func nonDecodableProperty(name: String, type: String) -> Self {
        Self(
            message: "Property '\(name)' contains a type that cannot conform to Decodable: '\(type)'.",
            id: "non-decodable-property",
        )
    }
}
