import SwiftSyntax
import SwiftSyntaxBuilder

// MARK: - Declarations

extension DeclSyntax {
    /// Whether this declaration is a type declaration named `name`.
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

extension DeclGroupSyntax {
    var inheritedTypeNames: [String] {
        inheritanceClause?.inheritedTypes.map(\.type.trimmedDescription) ?? []
    }

    /// Whether a macro attribute named `name` is attached to this declaration,
    /// e.g. `@Decodable` or `@FormaMacros.Decodable`.
    func hasMacroAttribute(named name: String) -> Bool {
        attributes.contains { element in
            guard case .attribute(let attribute) = element else {
                return false
            }

            let attributeName = attribute.attributeName.trimmedDescription
            return attributeName == name || attributeName.hasSuffix(".\(name)")
        }
    }
}

extension AttributeSyntax {
    /// The expression passed for the argument labeled `label`, if any.
    func argument(named label: String) -> ExprSyntax? {
        guard case .argumentList(let arguments) = self.arguments else {
            return nil
        }
        for argument in arguments where argument.label?.text == label {
            return argument.expression
        }
        return nil
    }
}

extension VariableDeclSyntax {
    var isStatic: Bool {
        modifiers.contains { modifier in
            let name = modifier.name.text
            return name == "static" || name == "class"
        }
    }
}

extension PatternBindingSyntax {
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

func isDecodableTypeName(_ name: String) -> Bool {
    name == "Decodable" || name == "Forma.Decodable" || name == "Forma::Decodable"
}

func isEncodableTypeName(_ name: String) -> Bool {
    name == "Encodable" || name == "Forma.Encodable" || name == "Forma::Encodable"
}

func accessLevel(of declaration: some DeclGroupSyntax) -> String {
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

// MARK: - Raw representable

extension DeclGroupSyntax {
    /// Whether the declaration can conform to `RawRepresentable`.
    ///
    /// The macro cannot resolve conformances, so this is a syntax-level
    /// approximation: an explicit `RawRepresentable` conformance, a raw type,
    /// a case with an explicit raw value, or declared `rawValue` requirements.
    var isRawRepresentable: Bool {
        inheritedTypeNames.contains(where: isRawRepresentableTypeName)
            || inheritedTypeNames.first.map(isRawValueTypeName) == true
            || hasCaseWithRawValue
            || hasRawValueRequirements
    }

    private var hasCaseWithRawValue: Bool {
        memberBlock.members.contains { member in
            guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else {
                return false
            }
            return caseDecl.elements.contains { $0.rawValue != nil }
        }
    }

    /// Whether the members required by `RawRepresentable` are declared,
    /// which covers a conformance declared in an extension.
    private var hasRawValueRequirements: Bool {
        var hasRawValue = false
        var hasInitializer = false
        for member in memberBlock.members {
            if let variable = member.decl.as(VariableDeclSyntax.self) {
                hasRawValue =
                    hasRawValue
                    || variable.bindings.contains { binding in
                        binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == "rawValue"
                    }
            }
            if let initializer = member.decl.as(InitializerDeclSyntax.self) {
                hasInitializer =
                    hasInitializer
                    || initializer.signature.parameterClause.parameters.contains { parameter in
                        parameter.firstName.text == "rawValue"
                    }
            }
        }
        return hasRawValue && hasInitializer
    }
}

/// The conformance extension for a `RawRepresentable` type.
///
/// `RawRepresentable` in FormaCore provides the implementation from the raw
/// value, so the extension only has to declare the conformance.
func rawRepresentableConformanceExtension(
    _ type: some TypeSyntaxProtocol,
    conformance: String,
) -> ExtensionDeclSyntax {
    let source = """
        extension \(type.trimmedDescription): \(conformance) {
        }
        """
    return DeclSyntax(stringLiteral: source).cast(ExtensionDeclSyntax.self)
}

func isRawRepresentableTypeName(_ name: String) -> Bool {
    unqualifiedSwiftName(name) == "RawRepresentable"
}

/// Whether `name` can be the raw type of an enum.
func isRawValueTypeName(_ name: String) -> Bool {
    switch unqualifiedSwiftName(name) {
    case "String", "Character",
        "Int", "Int8", "Int16", "Int32", "Int64", "Int128",
        "UInt", "UInt8", "UInt16", "UInt32", "UInt64", "UInt128",
        "Float", "Float16", "Double":
        return true
    default:
        return false
    }
}

/// The name without a `Swift` module qualifier, which is written with either
/// `.` or `::`.
private func unqualifiedSwiftName(_ name: String) -> String {
    for prefix in ["Swift.", "Swift::"] where name.hasPrefix(prefix) {
        return String(name.dropFirst(prefix.count))
    }
    return name
}

// MARK: - Coding keys

/// The strategy used for the string values of generated `CodingKeys`.
///
/// This mirrors `CodingKeyStrategy` in `FormaMacros`; the macro plugin cannot
/// import the module it expands from.
enum CodingKeyStrategy {
    case `default`
    case snakecased

    init(of node: AttributeSyntax) {
        guard let expression = node.argument(named: "keyStrategy"),
            let memberAccess = expression.as(MemberAccessExprSyntax.self),
            memberAccess.declName.baseName.text == "snakecased"
        else {
            self = .default
            return
        }
        self = .snakecased
    }

    /// The string value of the coding key for the property named `name`.
    func codingKey(for name: String) -> String {
        let name = name.unescapedIdentifier
        switch self {
        case .default:
            return name
        case .snakecased:
            return name.lowerSnakeCaseFromLowerCamelCase()
        }
    }
}

extension String {
    /// The identifier without the backticks that escape a keyword.
    var unescapedIdentifier: String {
        guard count >= 2, hasPrefix("`"), hasSuffix("`") else {
            return self
        }
        return String(dropFirst().dropLast())
    }

    /// Converts lower camel case to lower snake case.
    ///
    /// Leading and trailing underscores are preserved, and every uppercase
    /// letter is lowercased and prefixed with an underscore. This matches
    /// `JSONEncoder.Options.KeyEncodingStrategy.convertToSnakeCase`.
    func lowerSnakeCaseFromLowerCamelCase() -> String {
        guard let firstNonUnderscore = self.firstIndex(where: { $0 != "_" }) else {
            return self
        }

        var lastNonUnderscore = self.index(before: self.endIndex)
        while lastNonUnderscore > firstNonUnderscore, self[lastNonUnderscore] == "_" {
            lastNonUnderscore = self.index(before: lastNonUnderscore)
        }

        var snakeCase = ""
        for character in self[firstNonUnderscore...lastNonUnderscore] {
            if character.isUppercase {
                snakeCase.append("_")
                snakeCase.append(contentsOf: character.lowercased())
            } else {
                snakeCase.append(character)
            }
        }

        let leadingUnderscores = self[..<firstNonUnderscore]
        let trailingUnderscores = self[self.index(after: lastNonUnderscore)...]
        return leadingUnderscores + snakeCase + trailingUnderscores
    }
}

// MARK: - Types

extension TypeSyntax {
    /// Finds a syntactically obvious type that can neither be decoded nor encoded.
    ///
    /// The macro cannot resolve user-defined conformances, so this only reports
    /// types that can never conform: function types, tuples and metatypes.
    /// Containers are inspected recursively because their element types must
    /// also conform.
    var firstNonCodableType: TypeSyntax? {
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
            return element.type.firstNonCodableType
        }

        if let optional = self.as(OptionalTypeSyntax.self) {
            return optional.wrappedType.firstNonCodableType
        }
        if let optional = self.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            return optional.wrappedType.firstNonCodableType
        }
        if let array = self.as(ArrayTypeSyntax.self) {
            return array.element.firstNonCodableType
        }
        if let dictionary = self.as(DictionaryTypeSyntax.self) {
            return dictionary.value.firstNonCodableType
        }
        if let attributed = self.as(AttributedTypeSyntax.self) {
            return attributed.baseType.firstNonCodableType
        }
        if let composition = self.as(CompositionTypeSyntax.self) {
            for element in composition.elements {
                if let nonCodable = element.type.firstNonCodableType {
                    return nonCodable
                }
            }
        }

        return nil
    }
}
