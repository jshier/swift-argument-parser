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
import SwiftSyntax
import SwiftSyntaxBuilder

/// The names of an option or a flag, as its attribute gives them.
///
/// With these, parsing makes the definition only if the input has one of the
/// names. They have to be known for certain, so an attribute that's written in
/// any but the usual ways has none, and its definition is always made.
struct StaticNames {
  private(set) var long: String?
  private(set) var short: String?

  /// The names as arguments that follow a property.
  var arguments: String {
    "long: \(Self.literal(long)), short: \(Self.literal(short))"
  }

  /// Reads the names of the property with the given name.
  ///
  /// Returns `nil` if the property isn't an option or a simple flag, or if its
  /// names can't be read.
  init?(of variable: VariableDeclSyntax, named property: String) {
    let attributes = variable.attributes.compactMap {
      $0.as(AttributeSyntax.self)
    }
    guard
      let attribute = attributes.first(where: {
        $0.unqualifiedName == "Option" || $0.unqualifiedName == "Flag"
      })
    else { return nil }

    let arguments: [LabeledExprSyntax]
    switch attribute.arguments {
    case nil: arguments = []
    case .argumentList(let list): arguments = Array(list)
    default: return nil
    }

    // A flag can also count, have an inverse, or have a name for each of its
    // cases, none of which its attribute's name says.
    if attribute.unqualifiedName == "Flag" {
      let value = variable.bindings.first?.initializer?.value
      guard value?.is(BooleanLiteralExprSyntax.self) == true,
        arguments.allSatisfy({ ["name", "help"].contains($0.label?.text) })
      else { return nil }
    }

    guard
      let name = arguments.first(where: { $0.label?.text == "name" })?
        .expression
    else {
      guard add(.long, of: property) else { return nil }
      return
    }
    if let list = name.as(ArrayExprSyntax.self) {
      for element in list.elements {
        guard let name = Name(element.expression), add(name, of: property)
        else { return nil }
      }
    } else if name.memberName == "shortAndLong" {
      guard add(.long, of: property), add(.short, of: property)
      else { return nil }
    } else {
      guard let name = Name(name), add(name, of: property) else { return nil }
    }
  }

  private enum Name {
    case long, short
    case customLong(String)
    case customShort(String)

    init?(_ expression: ExprSyntax) {
      switch expression.memberName {
      case "long": self = .long
      case "short": self = .short
      default:
        guard let call = expression.as(FunctionCallExprSyntax.self),
          call.trailingClosure == nil, call.arguments.count == 1,
          let argument = call.arguments.first, argument.label == nil,
          let value = argument.expression.as(StringLiteralExprSyntax.self)?
            .representedLiteralValue
        else { return nil }
        switch call.calledExpression.memberName {
        case "customLong": self = .customLong(value)
        case "customShort": self = .customShort(value)
        default: return nil
        }
      }
    }
  }

  /// Adds a name, unless there's one of its kind already.
  private mutating func add(_ name: Name, of property: String) -> Bool {
    switch name {
    case .long:
      guard long == nil, let name = Self.optionName(ofProperty: property)
      else { return false }
      long = name
    case .customLong(let name):
      guard long == nil else { return false }
      long = name
    case .short:
      guard short == nil, let first = property.first else { return false }
      short = String(first)
    case .customShort(let name):
      guard short == nil, name.count == 1 else { return false }
      short = name
    }
    return true
  }

  /// Converts a property's name to an option's as `ArgumentParser` does, or
  /// returns `nil` if it isn't ASCII.
  static func optionName(ofProperty property: String) -> String? {
    let bytes = Array(property.utf8)
    guard bytes.allSatisfy({ $0 < 0x80 }) else { return nil }

    func isUppercase(_ byte: UInt8) -> Bool {
      (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(byte)
    }
    func isLowercase(_ byte: UInt8) -> Bool {
      (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(byte)
    }

    let separator = UInt8(ascii: "-")
    var result: [UInt8] = []
    var separateOnUppercase = true
    for index in bytes.indices {
      let byte = bytes[index]
      if isUppercase(byte) {
        if separateOnUppercase, !result.isEmpty { result.append(separator) }
        // The last letter of an acronym starts the next word, like "L" in
        // "URLSession".
        separateOnUppercase =
          index + 2 < bytes.count && isUppercase(bytes[index + 1])
          && isLowercase(bytes[index + 2])
        result.append(byte | 0x20)
      } else {
        separateOnUppercase = byte != separator
        result.append(byte)
      }
    }
    return String(decoding: result, as: UTF8.self)
  }

  private static func literal(_ value: String?) -> String {
    value.map { StringLiteralExprSyntax(content: $0).trimmedDescription }
      ?? "nil"
  }
}

extension ExprSyntax {
  /// The name of a member written without its type, as `.name`.
  fileprivate var memberName: String? {
    guard let member = self.as(MemberAccessExprSyntax.self), member.base == nil
    else { return nil }
    return member.declName.baseName.text
  }
}
#endif
