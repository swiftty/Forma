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
            !structDecl.isRawRepresentable,
            !structDecl.hasManualDecodableConformance,
            !structDecl.hasDecodableInitializer,
            isNested(structDecl, in: context)
        else {
            return []
        }

        let aliases = storedProperties(of: structDecl, in: context, diagnose: false)
            .filter { $0.isOptional != nil }
        // An `@inlinable` initializer in the generated extension can only
        // reference the aliases when they are usable from inline.
        let inlinable = !accessLevel(of: structDecl).isEmpty
        return aliases.map { property in
            DeclSyntax(
                stringLiteral: inlinable
                    ? "@usableFromInline typealias \(property.typeAliasName) = \(property.type)"
                    : "private typealias \(property.typeAliasName) = \(property.type)"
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
        // `RawRepresentable` types decode the raw value instead of their
        // members, including enums backed by a raw type.
        if (declaration.is(StructDeclSyntax.self) || declaration.is(EnumDeclSyntax.self)),
            declaration.isRawRepresentable
        {
            // A manual conformance already provides everything the macro would add.
            guard !declaration.hasManualDecodableConformance else {
                return []
            }
            return [
                rawRepresentableConformanceExtension(type, conformance: "Forma::Decodable")
            ]
        }

        guard let structDecl = declaration.as(StructDeclSyntax.self) else {
            context.diagnose(
                Diagnostic(
                    node: Syntax(declaration),
                    message: DecodableMacroDiagnostic.requiresStructOrRawRepresentableType,
                )
            )
            return []
        }

        // A manual conformance already provides everything the macro would add.
        guard !structDecl.hasManualDecodableConformance else {
            return []
        }

        let properties = storedProperties(of: structDecl, in: context)
        let keyStrategy = CodingKeyStrategy(of: node)
        let hasCodingKeys = structDecl.memberBlock.members.contains { member in
            member.decl.declaresType(named: "CodingKeys")
        }
        let hasInitializer = structDecl.hasDecodableInitializer
        let typeAliasesProperties = isNested(structDecl, in: context)

        let accessLevel = accessLevel(of: structDecl)
        // Only `public` and `package` declarations can be inlined into other
        // modules, so only they get `@inlinable`. The helpers the generated
        // initializer references then become `@usableFromInline` instead of
        // `private`; for internal and private types nothing changes.
        let inlinable = !accessLevel.isEmpty
        var members: [String] = []

        if !hasInitializer {
            members.append(
                initializerSource(
                    accessLevel: accessLevel,
                    inlinable: inlinable,
                    properties: properties,
                    typeAliasesProperties: typeAliasesProperties,
                    in: context,
                )
            )
        }

        if !hasCodingKeys {
            members.append(
                codingKeysSource(
                    properties: properties,
                    keyStrategy: keyStrategy,
                    inlinable: inlinable,
                )
            )
        }

        if !hasInitializer,
            let inferredFieldTypes = inferredFieldTypesSource(
                properties: properties,
                inlinable: inlinable,
            )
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
            extension \(type.trimmedDescription): Forma::Decodable {
            \(memberSource)
            }
            """

        return [DeclSyntax(stringLiteral: source).cast(ExtensionDeclSyntax.self)]
    }
}

// MARK: - Properties

private struct StoredProperty {
    let name: String
    let type: String
    /// The initializer expression used to infer `type` when the declaration
    /// omits a type annotation.
    let inferredDefault: String?
    /// Whether the declared type is syntactically optional. `nil` when the
    /// type was inferred from a default value.
    let isOptional: Bool?
    /// Whether the property is wrapped by `Deferred`, in which case `type` is
    /// the wrapper type and the backing storage is decoded instead.
    let isDeferred: Bool

    var storageName: String { "_$\(name)" }

    /// The compiler-synthesized backing storage of a property wrapper.
    var backingName: String { "_\(name)" }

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
                var isDeferred = false

                if let type = binding.typeAnnotation?.type {
                    if let nonDecodableType = type.firstNonCodableType {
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

                    // A `@Deferred` property is stored in the wrapper's backing
                    // storage, so decode the wrapper type to let it capture the
                    // value instead of decoding the nested value eagerly.
                    if let wrapper = deferredWrapperName(of: variable) {
                        typeSource = "\(wrapper)<\(type.trimmedDescription)>"
                        isDeferred = true
                    } else {
                        typeSource = type.trimmedDescription
                    }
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
                        type: typeSource,
                        inferredDefault: inferredDefault,
                        isOptional: isOptional,
                        isDeferred: isDeferred,
                    )
                )
            }
        }

        return properties
    }

    static func initializerSource(
        accessLevel: String,
        inlinable: Bool,
        properties: [StoredProperty],
        typeAliasesProperties: Bool,
        in context: some MacroExpansionContext,
    ) -> String {
        var lines: [String] = [
            inlinable ? "@inlinable \(accessLevel)init(" : "\(accessLevel)init(",
            "    from decoder: inout some Forma::Decoder & ~Escapable,",
            "    context: inout DecodingContext",
            ") throws(Forma::DecodingError) {",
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
            "    let _propertyDecoder = Forma::ContainerValueDecoder<Void, DecodingContext>.decode {",
            "        decoder, context throws(Forma::DecodingError) in",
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
            "    _ = try decoder.container(keyedBy: CodingKeys.self) { container throws(Forma::DecodingError) in",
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
                if property.isDeferred {
                    lines.append(
                        "    self.\(property.backingName) = _storage.\(property.storageName) ?? \(property.reference(typeAliasesProperties: typeAliasesProperties)).resolvedNil"
                    )
                } else {
                    lines.append("    self.\(property.name) = _storage.\(property.storageName) ?? nil")
                }

            case .some(false):
                lines.append(contentsOf: [
                    "    guard let \(property.storageName) = _storage.\(property.storageName) else {",
                    "        throw Forma::DecodingError.dataCorrupted(",
                    "            .init(",
                    "                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.\(property.name).stringValue)]),",
                    "                debugDescription: \"Expected a value for key \\(CodingKeys.\(property.name).stringValue), but the key was not found.\",",
                    "            )",
                    "        )",
                    "    }",
                    "    self.\(property.isDeferred ? property.backingName : property.name) = \(property.storageName)",
                ])

            case .none:
                lines.append(contentsOf: [
                    "    if let \(property.storageName) = _storage.\(property.storageName) {",
                    "        self.\(property.name) = \(property.storageName)",
                    "    } else if let \(property.storageName) = (Swift.Optional<Any>.none as Any) as? \(property.reference(typeAliasesProperties: typeAliasesProperties)) {",
                    "        self.\(property.name) = \(property.storageName)",
                    "    } else {",
                    "        throw Forma::DecodingError.dataCorrupted(",
                    "            .init(",
                    "                codingPath: Forma::CodingPath(components: [.stringKey(CodingKeys.\(property.name).stringValue)]),",
                    "                debugDescription: \"Expected a value for key \\(CodingKeys.\(property.name).stringValue), but the key was not found.\",",
                    "            )",
                    "        )",
                    "    }",
                ])
            }
        }

        lines.append("}")

        lines.append("")
        lines.append(
            inlinable
                ? "@usableFromInline enum \(decodeHelperName) {"
                : "private enum \(decodeHelperName) {"
        )
        if inlinable {
            lines.append("    @usableFromInline")
        }
        lines.append("    static func decode<T: Forma::Decodable, Context: ~Copyable & ~Escapable>(")
        lines.append("        _ decoder: inout any Forma::Decoder & ~Escapable,")
        lines.append("        _ type: T.Type,")
        lines.append("        context: inout Context")
        lines.append("    ) throws(Forma::DecodingError) -> T where T.DecodingContext == Context {")
        lines.append("        try decoder.decode(T.self, with: &context)")
        lines.append("    }")
        if inlinable {
            lines.append("    @usableFromInline")
        }
        lines.append("    @_disfavoredOverload")
        lines.append("    static func decode<T: Forma::Decodable, Context: ~Copyable & ~Escapable>(")
        lines.append("        _ decoder: inout any Forma::Decoder & ~Escapable,")
        lines.append("        _ type: T.Type,")
        lines.append("        context: inout Context")
        lines.append("    ) throws(Forma::DecodingError) -> T where T.DecodingContext == Void {")
        lines.append("        try decoder.decode(T.self)")
        lines.append("    }")
        lines.append("}")

        lines.append("")
        lines.append(
            inlinable
                ? "@usableFromInline struct \(storageName) {"
                : "private struct \(storageName) {"
        )
        for property in properties {
            if inlinable {
                lines.append("    @usableFromInline")
            }
            lines.append(
                "    var \(property.storageName): \(property.reference(typeAliasesProperties: typeAliasesProperties))?"
            )
        }
        if inlinable {
            // The implicit memberwise initializer is internal, so an
            // `@inlinable` initializer cannot use it; declare it explicitly.
            lines.append("    @usableFromInline")
            lines.append("    init() {}")
        }
        lines.append("}")

        return lines.joined(separator: "\n")
    }

    static func codingKeysSource(
        properties: [StoredProperty],
        keyStrategy: CodingKeyStrategy,
        inlinable: Bool,
    ) -> String {
        if properties.isEmpty {
            return inlinable
                ? "@usableFromInline enum CodingKeys: CodingKey {}"
                : "private enum CodingKeys: CodingKey {}"
        } else {
            var lines = [
                inlinable
                    ? "@usableFromInline enum CodingKeys: String, CodingKey {"
                    : "private enum CodingKeys: String, CodingKey {"
            ]
            lines.append(
                contentsOf: properties.map { property in
                    let key = keyStrategy.codingKey(for: property.name)
                    guard key != property.name.unescapedIdentifier else {
                        return "    case \(property.name)"
                    }
                    return "    case \(property.name) = \"\(key)\""
                }
            )
            if inlinable {
                // The synthesized `init?(stringValue:)` and
                // `init?(intValue:)` of a raw-value enum are internal, so
                // an `@inlinable` initializer cannot call them; declare
                // them explicitly instead.
                lines.append("")
                lines.append("    @usableFromInline")
                lines.append("    init?(stringValue: String) {")
                lines.append("        self.init(rawValue: stringValue)")
                lines.append("    }")
                lines.append("")
                lines.append("    @usableFromInline")
                lines.append("    init?(intValue: Int) {")
                lines.append("        self.init(stringValue: \"\\(intValue)\")")
                lines.append("    }")
            }
            lines.append("}")
            return lines.joined(separator: "\n")
        }
    }

    static func inferredFieldTypesSource(
        properties: [StoredProperty],
        inlinable: Bool,
    ) -> String? {
        let inferred = properties.filter { $0.inferredDefault != nil }
        guard !inferred.isEmpty else {
            return nil
        }

        var lines: [String] = [
            inlinable
                ? "@usableFromInline protocol _$FieldTypes {"
                : "private protocol _$FieldTypes {"
        ]
        for property in inferred {
            lines.append("    associatedtype _$\(property.name)")
            lines.append("    static var _$\(property.name)Default: _$\(property.name) { get }")
        }
        lines.append("}")
        lines.append("")
        lines.append(
            inlinable
                ? "@usableFromInline enum _$FieldWitness: _$FieldTypes {"
                : "private enum _$FieldWitness: _$FieldTypes {"
        )
        for property in inferred {
            if inlinable {
                lines.append("    @usableFromInline")
            }
            lines.append("    static let _$\(property.name)Default = \(property.inferredDefault!)")
        }
        lines.append("}")
        return lines.joined(separator: "\n")
    }
}

// MARK: - Helpers

private extension DeclGroupSyntax {
    /// A manual conformance already provides everything the macro would add.
    var hasManualDecodableConformance: Bool {
        inheritedTypeNames.contains(where: isDecodableTypeName)
    }
}

private extension StructDeclSyntax {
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

/// The name of the `Deferred` property wrapper attribute as written, if any.
///
/// Only `Deferred` is special-cased: the macro cannot resolve conformances, and
/// other wrappers (e.g. `Published`) may not be decodable themselves, so they
/// keep being decoded through their wrapped value.
private func deferredWrapperName(of variable: VariableDeclSyntax) -> String? {
    for element in variable.attributes {
        guard case .attribute(let attribute) = element else {
            continue
        }
        let name = attribute.attributeName.trimmedDescription
        if name == "Deferred"
            || name == "Forma.Deferred"
            || name == "Forma::Deferred"
        {
            return name
        }
    }
    return nil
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
        self.diagnosticID = MessageID(domain: "FormaMacros", id: id)
        self.severity = severity
    }

    static let requiresStructOrRawRepresentableType = Self(
        message: "@Decodable can only be applied to a structure or a RawRepresentable type.",
        id: "requires-struct-or-raw-representable-type",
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
