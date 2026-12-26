//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Argument Parser open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//

#if Macros
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct DirectParsingMacro: MemberMacro {
  public static func expansion(
    of node: AttributeSyntax,
    providingMembersOf declaration: some DeclGroupSyntax,
    conformingTo protocols: [TypeSyntax],
    in context: some MacroExpansionContext
  ) throws -> [DeclSyntax] {
    guard declaration.is(StructDeclSyntax.self) else {
      context.diagnose(
        Diagnostic(node: node, message: DirectParsingError.notAStructure))
      return []
    }
    if let decoding = declaration.memberBlock.members.lazy
      .compactMap({ $0.decl.as(InitializerDeclSyntax.self) })
      .first(where: \.isDecoding)
    {
      context.diagnose(
        Diagnostic(node: decoding, message: DirectParsingError.customDecoding))
      return []
    }

    var properties = PropertyList()
    let members = properties.read(declaration.memberBlock.members)
    if let attribute = properties.conditionalAttributes.first {
      context.diagnose(
        Diagnostic(
          node: attribute, message: DirectParsingError.conditionalAttribute))
      return []
    }
    let access = accessModifier(of: declaration, in: context)

    let nameCases = PropertyName.Kind.allCases.compactMap { kind -> String? in
      let cases = members.cases { property in
        let names = property.names?.filter { $0.kind == kind } ?? []
        guard !names.isEmpty else { return nil }
        let patterns = names.map { $0.text.debugDescription }
          .joined(separator: ", ")
        return "case \(patterns): return \(property.index)"
      }
      guard cases.contains(where: { $0.hasPrefix("case") }) else { return nil }
      return """
        case .\(kind):
        switch name {
        \(cases.joined(separator: "\n"))
        default: return nil
        }
        """
    }
    let visits = members.cases { property in
      "case \(property.index): \(property.visit)"
    }

    var generated: [DeclSyntax] = [
      """
      \(raw: access)nonisolated static var _propertyCount: Swift.Int {
        \(raw: properties.count)
      }
      """
    ]
    if !nameCases.isEmpty {
      let isComplete = nameCases.count == PropertyName.Kind.allCases.count
      generated.append(
        """
        \(raw: access)nonisolated static func _propertyIndex(
          _ kind: ArgumentParser._PropertyNameKind, _ name: Swift.String
        ) -> Swift.Int? {
          switch kind {
          \(raw: nameCases.joined(separator: "\n"))
          \(raw: isComplete ? "" : "default: return nil")
          }
        }
        """)
    }
    if !visits.isEmpty {
      generated.append(
        """
        \(raw: access)nonisolated mutating func _visitProperty(
          at index: Swift.Int, _ visitor: inout ArgumentParser._PropertyVisitor
        ) throws {
          switch index {
          \(raw: visits.joined(separator: "\n"))
          default: break
          }
        }
        """)
    }
    return generated
  }

  /// The modifier that the generated members need: a type's members have to be
  /// as accessible as the type for the protocol's requirements.
  private static func accessModifier(
    of declaration: some DeclGroupSyntax, in context: some MacroExpansionContext
  ) -> String {
    var level = declaration.modifiers.accessLevel
    // An extension's modifier is the default for the types in it.
    if level == nil,
      let enclosing = context.lexicalContext.first?.as(ExtensionDeclSyntax.self)
    {
      level = enclosing.modifiers.accessLevel
    }
    switch level {
    case .public: return "public "
    case .package: return "package "
    default: return ""
    }
  }
}

extension DeclModifierListSyntax {
  fileprivate var accessLevel: Keyword? {
    for modifier in self where modifier.detail == nil {
      if case .keyword(let keyword) = modifier.name.tokenKind,
        [.public, .package, .internal, .fileprivate, .private]
          .contains(keyword)
      {
        return keyword
      }
    }
    return nil
  }
}

enum DirectParsingError: String, DiagnosticMessage {
  case notAStructure = "'@DirectParsing' can only be applied to a structure"
  case customDecoding =
    "'@DirectParsing' needs the synthesized 'init(from:)', since it doesn't call one that's written out"

  case conditionalAttribute =
    "'@DirectParsing' can't read attributes in a condition; put the whole property in '#if'"

  var message: String { rawValue }
  var diagnosticID: MessageID {
    MessageID(domain: "ArgumentParserMacros", id: "\(self)")
  }
  var severity: DiagnosticSeverity { .error }
}

extension InitializerDeclSyntax {
  fileprivate var isDecoding: Bool {
    let parameters = signature.parameterClause.parameters
    guard parameters.count == 1, let parameter = parameters.first else {
      return false
    }
    let type = parameter.type.trimmedDescription
    return parameter.firstName.text == "from"
      && (type == "Decoder" || type.hasSuffix(" Decoder")
        || type.hasSuffix(".Decoder"))
  }
}

/// A stored property, and the code that visits it.
struct Property {
  var index: Int
  var visit: String
  /// The names of an option or flag, if the source says what they are.
  var names: [PropertyName]?
}

/// The stored properties of a type, with the `#if`s they're in.
indirect enum Member {
  case property(Property)
  case conditional([(condition: String, members: [Member])])
}

extension [Member] {
  /// The lines of a `switch` with a case for each property that has one.
  func cases(_ makeCase: (Property) -> String?) -> [String] {
    flatMap { member -> [String] in
      switch member {
      case .property(let property):
        return makeCase(property).map { [$0] } ?? []
      case .conditional(let clauses):
        let lines = clauses.map { clause in
          (clause.condition, clause.members.cases(makeCase))
        }
        guard lines.contains(where: { !$0.1.isEmpty }) else { return [] }
        return lines.flatMap { [$0.0] + $0.1 } + ["#endif"]
      }
    }
  }
}

struct PropertyList {
  private(set) var count = 0
  private(set) var conditionalAttributes: [IfConfigDeclSyntax] = []

  mutating func read(_ members: MemberBlockItemListSyntax) -> [Member] {
    members.flatMap { member -> [Member] in
      if let variable = member.decl.as(VariableDeclSyntax.self) {
        return read(variable)
      }
      if let conditional = member.decl.as(IfConfigDeclSyntax.self) {
        return [
          .conditional(
            conditional.clauses.map { clause in
              let keyword = clause.poundKeyword.text
              let condition =
                clause.condition.map { "\(keyword) \($0.trimmed)" } ?? keyword
              guard case .decls(let members) = clause.elements else {
                return (condition, [])
              }
              return (condition, read(members))
            })
        ]
      }
      return []
    }
  }

  private mutating func read(_ variable: VariableDeclSyntax) -> [Member] {
    let isStatic = variable.modifiers.contains {
      $0.name.tokenKind == .keyword(.static)
        || $0.name.tokenKind == .keyword(.class)
    }
    guard !isStatic else { return [] }
    for case .ifConfigDecl(let conditional) in variable.attributes {
      conditionalAttributes.append(conditional)
    }
    return variable.bindings.compactMap { binding in
      guard binding.isStored,
        let pattern = binding.pattern.as(IdentifierPatternSyntax.self)
      else { return nil }
      let name = pattern.identifier.withoutBackticks
      defer { count += 1 }
      guard let (wrapper, attribute) = variable.argumentWrapper else {
        return .property(
          Property(
            index: count,
            visit: "visitor.visit(unparsed: \(name.debugDescription))"))
      }

      // The name of the wrapper's storage, as reflection has it.
      let storage = "_\(name)"
      var arguments = "&self.\(storage), \(storage.debugDescription)"
      var names: [PropertyName]?
      if wrapper.isNamed {
        names = attribute.names(
          of: wrapper, propertyName: name, binding: binding)
        arguments += ", isNameKnown: \(names != nil)"
      }
      return .property(
        Property(
          index: count, visit: "try visitor.visit(\(arguments))", names: names))
    }
  }
}

/// The property wrappers of the library.
enum ArgumentWrapper: String {
  case argument = "Argument"
  case flag = "Flag"
  case option = "Option"
  case optionGroup = "OptionGroup"
  case parentCommand = "ParentCommand"

  var isNamed: Bool { self == .flag || self == .option }
}

extension TokenSyntax {
  fileprivate var withoutBackticks: String {
    let text = text
    guard text.count > 2, text.first == "`", text.last == "`" else {
      return text
    }
    return String(text.dropFirst().dropLast())
  }
}

extension PatternBindingSyntax {
  fileprivate var isStored: Bool {
    switch accessorBlock?.accessors {
    case nil:
      return true
    case .getter:
      return false
    case .accessors(let accessors):
      // A property with observers is stored.
      return accessors.allSatisfy {
        $0.accessorSpecifier.tokenKind == .keyword(.willSet)
          || $0.accessorSpecifier.tokenKind == .keyword(.didSet)
      }
    }
  }
}

extension VariableDeclSyntax {
  fileprivate var argumentWrapper: (ArgumentWrapper, AttributeSyntax)? {
    for case .attribute(let attribute) in attributes {
      let name: String?
      if let type = attribute.attributeName.as(IdentifierTypeSyntax.self) {
        name = type.name.text
      } else if let type = attribute.attributeName.as(MemberTypeSyntax.self),
        type.baseType.trimmedDescription == "ArgumentParser"
      {
        name = type.name.text
      } else {
        name = nil
      }
      if let wrapper = name.flatMap(ArgumentWrapper.init) {
        return (wrapper, attribute)
      }
    }
    return nil
  }
}
#endif
