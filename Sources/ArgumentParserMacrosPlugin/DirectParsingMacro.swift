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

/// Implements the requirements that hand over a `ParsableArguments` type's
/// properties.
public enum DirectParsingMacro: ExtensionMacro {
  public static func expansion(
    of node: AttributeSyntax,
    attachedTo declaration: some DeclGroupSyntax,
    providingExtensionsOf type: some TypeSyntaxProtocol,
    conformingTo protocols: [TypeSyntax],
    in context: some MacroExpansionContext
  ) throws -> [ExtensionDeclSyntax] {
    guard declaration.is(StructDeclSyntax.self) else {
      context.diagnose(
        Diagnostic(
          node: node, message: DirectParsingDiagnostic.notAStructure))
      return []
    }

    var collector = PropertyCollector()
    collector.collect(declaration.memberBlock.members)
    guard collector.diagnostics.isEmpty else {
      collector.diagnostics.forEach(context.diagnose)
      return []
    }

    let expects = "describer.expectProperties(\(collector.properties.count))"
    let describes = collector.properties.statements { property in
      "describer.describe(\(property.nameLiteral), &\(property.storage)\(property.names.map { ", \($0.arguments)" } ?? ""))"
    }
    let decodes = collector.properties.statements { property in
      "try decoder.decode(\(property.nameLiteral), into: &\(property.storage))"
    }
    return [
      try ExtensionDeclSyntax(
        """
        extension \(type.trimmed) {
          public nonisolated static var _handsOverProperties: Swift.Bool {
            true
          }

          public nonisolated mutating func _describeProperties(
            to describer: inout ArgumentParser._PropertyDescriber
          ) {
            \(raw: collector.properties.isEmpty ? "" : "\(expects)\n\(describes)")
          }

          public nonisolated mutating func _decodeProperties(
            from decoder: ArgumentParser._PropertyDecoder
          ) throws {
            \(raw: decodes)
          }
        }
        """)
    ]
  }
}

/// A stored property with a property wrapper.
///
/// The wrapper can be one of this library's, an alias of one, or any other.
/// The compiler tells them apart, by which overload each is passed to.
struct WrappedProperty {
  var name: String

  /// The names of the option or flag, if they can be read from its attribute.
  var names: StaticNames?

  /// The name as a string literal.
  ///
  /// Names can hold any character between
  /// backticks but for a few, none of which need an escape.
  var nameLiteral: String { "\"\(name)\"" }

  /// The property that holds the property wrapper.
  var storage: String {
    let storage = "_\(name)"
    let isIdentifier = storage.unicodeScalars.allSatisfy {
      $0 == "_" || $0.properties.isXIDContinue || $0.properties.isEmoji
    }
    return isIdentifier ? storage : "`\(storage)`"
  }
}

/// The properties of a type, in the order and under the conditions they're
/// declared with.
indirect enum PropertyItem {
  case property(WrappedProperty)
  case conditional([(keyword: String, items: [PropertyItem])])
}

extension [PropertyItem] {
  /// Makes a statement for each property, one to a line.
  func statements(_ statement: (WrappedProperty) -> String) -> String {
    map { item in
      switch item {
      case .property(let property):
        return statement(property)
      case .conditional(let clauses):
        return clauses.map { clause in
          "\(clause.keyword)\n\(clause.items.statements(statement))\n"
        }.joined() + "#endif"
      }
    }
    .joined(separator: "\n")
  }

  /// The most properties there can be, whatever the conditions.
  var count: Int {
    reduce(0) { count, item in
      switch item {
      case .property: count + 1
      case .conditional(let clauses):
        count + (clauses.map(\.items.count).max() ?? 0)
      }
    }
  }
}

/// Finds a type's wrapped properties, and what the macro can't handle.
struct PropertyCollector {
  private(set) var properties: [PropertyItem] = []
  private(set) var diagnostics: [Diagnostic] = []

  mutating func collect(_ members: MemberBlockItemListSyntax) {
    properties += items(in: members)
  }

  private mutating func items(
    in members: MemberBlockItemListSyntax
  ) -> [PropertyItem] {
    var items: [PropertyItem] = []
    for member in members {
      if let variable = member.decl.as(VariableDeclSyntax.self) {
        if let property = wrappedProperty(variable) {
          items.append(.property(property))
        }
      } else if let conditional = member.decl.as(IfConfigDeclSyntax.self) {
        if let item = conditionalItem(conditional) { items.append(item) }
      } else if let initializer = member.decl.as(InitializerDeclSyntax.self),
        initializer.isDecoding
      {
        diagnostics.append(
          Diagnostic(
            node: initializer.initKeyword,
            message: DirectParsingDiagnostic.customDecoding))
      }
    }
    return items
  }

  private mutating func conditionalItem(
    _ conditional: IfConfigDeclSyntax
  ) -> PropertyItem? {
    var clauses: [(keyword: String, items: [PropertyItem])] = []
    for clause in conditional.clauses {
      var keyword = clause.poundKeyword.text
      if let condition = clause.condition {
        keyword += " \(condition.trimmedDescription)"
      }
      let members =
        clause.elements?.as(MemberBlockItemListSyntax.self).map {
          items(in: $0)
        } ?? []
      clauses.append((keyword, members))
    }
    return clauses.allSatisfy { $0.items.isEmpty }
      ? nil : .conditional(clauses)
  }

  /// Returns the property that `variable` declares if it has a wrapper.
  private mutating func wrappedProperty(
    _ variable: VariableDeclSyntax
  ) -> WrappedProperty? {
    var isWrapped = false
    for attribute in variable.attributes {
      guard let attribute = attribute.as(AttributeSyntax.self) else {
        // Conditions around attributes can't be repeated around the property.
        diagnostics.append(
          Diagnostic(
            node: attribute,
            message: DirectParsingDiagnostic.conditionalAttribute))
        continue
      }
      // The language's own attributes are lowercase, and by convention types
      // aren't. A global actor is a type too, but doesn't wrap anything.
      if let name = attribute.unqualifiedName,
        name.first?.isUppercase == true, !name.hasSuffix("Actor")
      {
        isWrapped = true
      }
    }
    guard isWrapped,
      let pattern = variable.bindings.first?.pattern
        .as(IdentifierPatternSyntax.self),
      let name = pattern.identifier.identifier?.name
    else { return nil }
    return WrappedProperty(
      name: name, names: StaticNames(of: variable, named: name))
  }
}

extension AttributeSyntax {
  /// The attribute's name without its module's or its generic arguments.
  var unqualifiedName: String? {
    if let member = attributeName.as(MemberTypeSyntax.self) {
      return member.name.text
    }
    return attributeName.as(IdentifierTypeSyntax.self)?.name.text
  }
}

extension InitializerDeclSyntax {
  /// Whether this initializer decodes the type.
  fileprivate var isDecoding: Bool {
    let parameters = signature.parameterClause.parameters
    return parameters.count == 1 && parameters.first?.firstName.text == "from"
      && ["Decoder", "any Decoder", "Swift.Decoder", "any Swift.Decoder"]
        .contains(parameters.first?.type.trimmedDescription)
  }
}

enum DirectParsingDiagnostic: DiagnosticMessage {
  case notAStructure
  case customDecoding
  case conditionalAttribute

  var message: String {
    switch self {
    case .notAStructure:
      return "'@DirectParsing' can only be attached to a structure"
    case .customDecoding:
      return
        "'@DirectParsing' sets properties without calling 'init(from:)'; remove one of them"
    case .conditionalAttribute:
      return
        "'@DirectParsing' doesn't support conditional attributes; put the condition around the whole property"
    }
  }

  var diagnosticID: MessageID {
    let id: String
    switch self {
    case .notAStructure: id = "notAStructure"
    case .customDecoding: id = "customDecoding"
    case .conditionalAttribute: id = "conditionalAttribute"
    }
    return MessageID(domain: "ArgumentParserMacros", id: id)
  }

  var severity: DiagnosticSeverity { .error }
}
#endif
