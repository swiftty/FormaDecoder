import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros
import SwiftDiagnostics

struct DecodableMacro: ExtensionMacro {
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
        guard !structDecl.inheritedTypeNames.contains(where: isDecodableTypeName) else {
            return []
        }

        let properties = storedProperties(of: structDecl, in: context)
        let hasCodingKeys = structDecl.memberBlock.members.contains { member in
            member.decl.declaresType(named: "CodingKeys")
        }
        let hasInitializer = structDecl.memberBlock.members.contains { member in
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

        let accessLevel = accessLevel(of: structDecl)
        var members: [String] = []

        if !hasInitializer {
            members.append(
                initializerSource(
                    accessLevel: accessLevel,
                    properties: properties,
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
    let type: String
    /// The initializer expression used to infer `type` when the declaration
    /// omits a type annotation.
    let inferredDefault: String?
}

private extension DecodableMacro {
    static func storedProperties(
        of declaration: StructDeclSyntax,
        in context: some MacroExpansionContext,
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
                    context.diagnose(
                        Diagnostic(
                            node: Syntax(binding.pattern),
                            message: DecodableMacroDiagnostic.unsupportedPropertyPattern,
                        )
                    )
                    continue
                }

                guard binding.isStoredProperty else {
                    continue
                }

                let name = identifier.identifier.trimmedDescription
                let typeSource: String
                let inferredDefault: String?

                if let type = binding.typeAnnotation?.type {
                    if let nonDecodableType = type.firstNonDecodableType {
                        context.diagnose(
                            Diagnostic(
                                node: Syntax(nonDecodableType),
                                message: DecodableMacroDiagnostic.nonDecodableProperty(
                                    name: identifier.identifier.text,
                                    type: nonDecodableType.trimmedDescription,
                                ),
                            )
                        )
                        continue
                    }

                    typeSource = type.trimmedDescription
                    inferredDefault = nil
                } else {
                    guard let initializer = binding.initializer else {
                        context.diagnose(
                            Diagnostic(
                                node: Syntax(binding.pattern),
                                message: DecodableMacroDiagnostic.missingPropertyType(
                                    identifier.identifier.text
                                ),
                            )
                        )
                        continue
                    }

                    typeSource = "_$FieldWitness._$\(name)"
                    inferredDefault = initializer.value.trimmedDescription
                }

                properties.append(
                    StoredProperty(
                        name: name,
                        type: typeSource,
                        inferredDefault: inferredDefault,
                    )
                )
            }
        }

        return properties
    }

    static func initializerSource(
        accessLevel: String,
        properties: [StoredProperty],
        in context: some MacroExpansionContext,
    ) -> String {
        var lines: [String] = [
            "\(accessLevel)init(",
            "    from decoder: inout some FormaDecoder::Decoder & ~Escapable,",
            "    context: inout DecodingContext",
            ") throws(FormaDecoder::DecodingError) {",
        ]

        // Unique names keep the temporaries from colliding with user-declared
        // members while still reading like the properties they hold. The
        // compiler-provided discriminator can start with `$`, which is reserved
        // for implicitly synthesized declarations, so replace it with `_`.
        let names = properties.map { property in
            let name = context.makeUniqueName(property.name).text
            return name.hasPrefix("$") ? "_\(name.dropFirst())" : name
        }

        switch properties.count {
        case 0:
            break

        case 1:
            let property = properties[0]
            let name = names[0]
            lines.append(contentsOf: [
                "    let \(name) = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in",
                "        try container.decode(",
                "            with: &context,",
                "            to: { (\(name): \(property.type)) in \(name) },",
                "            (",
                "                (.\(property.name), .decode(\(property.type).self)),",
                "            ),",
                "        )",
                "    }",
                "    self.\(property.name) = \(name)",
            ])

        default:
            let parameters =
                zip(names, properties)
                .map { "\($0): \($1.type)" }
                .joined(separator: ", ")
            let values = names.joined(separator: ", ")

            lines.append(contentsOf: [
                "    let (\(values)) = try decoder.decode(keyedBy: CodingKeys.self) { container throws(FormaDecoder::DecodingError) in",
                "        try container.decode(",
                "            with: &context,",
                "            to: { (\(parameters)) in (\(values)) },",
                "            (",
            ])
            lines.append(
                contentsOf: properties.map {
                    "                (.\($0.name), .decode(\($0.type).self)),"
                })
            lines.append(contentsOf: [
                "            ),",
                "        )",
                "    }",
            ])
            lines.append(
                contentsOf: zip(names, properties).map {
                    "    self.\($1.name) = \($0)"
                })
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
}

private extension TypeSyntax {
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
