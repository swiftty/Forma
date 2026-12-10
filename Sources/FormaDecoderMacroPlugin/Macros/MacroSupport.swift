import SwiftSyntax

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

extension StructDeclSyntax {
    var inheritedTypeNames: [String] {
        inheritanceClause?.inheritedTypes.map(\.type.trimmedDescription) ?? []
    }

    /// Whether a macro attribute named `name` is attached to this declaration,
    /// e.g. `@Decodable` or `@FormaDecoderMacros.Decodable`.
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
    name == "Decodable" || name == "FormaDecoder.Decodable" || name == "FormaDecoder::Decodable"
}

func isEncodableTypeName(_ name: String) -> Bool {
    name == "Encodable" || name == "FormaDecoder.Encodable" || name == "FormaDecoder::Encodable"
}

func accessLevel(of declaration: StructDeclSyntax) -> String {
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
