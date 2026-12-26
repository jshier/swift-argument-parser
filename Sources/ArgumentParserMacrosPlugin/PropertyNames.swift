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

/// A name of an option or flag, as it's matched against the command line.
struct PropertyName {
  /// The cases of the library's `_PropertyNameKind`.
  enum Kind: CaseIterable {
    case long
    case short
    case longWithSingleDash
  }

  var kind: Kind
  var text: String
}

extension AttributeSyntax {
  /// The names that this `@Option` or `@Flag` gives a property, or `nil` if the
  /// source doesn't tell.
  func names(
    of wrapper: ArgumentWrapper, propertyName: String,
    binding: PatternBindingSyntax
  ) -> [PropertyName]? {
    var arguments: LabeledExprListSyntax = []
    switch self.arguments {
    case nil: break
    case .argumentList(let list): arguments = list
    default: return nil
    }

    let specification = arguments.first(where: { $0.label?.text == "name" })
    if wrapper == .flag {
      // An inversion adds names.
      if arguments.contains(where: { $0.label?.text == "inversion" }) {
        return nil
      }
      // The names of an `EnumerableFlag` are the type's, and it doesn't take
      // any here.
      if specification == nil, !binding.isBooleanOrCounter { return nil }
    }
    guard let specification else {
      return PropertyName.long(propertyName).map { [$0] }
    }
    return specification.expression.names(propertyName: propertyName)
  }
}

extension PatternBindingSyntax {
  fileprivate var isBooleanOrCounter: Bool {
    if let type = typeAnnotation?.type {
      return ["Bool", "Swift.Bool", "Int", "Swift.Int"]
        .contains(type.trimmedDescription)
    }
    return initializer?.value.is(BooleanLiteralExprSyntax.self) == true
  }
}

extension ExprSyntax {
  /// The value of this expression as a `NameSpecification`.
  fileprivate func names(propertyName: String) -> [PropertyName]? {
    if let array = self.as(ArrayExprSyntax.self) {
      var names: [PropertyName] = []
      for element in array.elements {
        guard let name = element.expression.name(propertyName: propertyName)
        else { return nil }
        names.append(name)
      }
      return names
    }
    if let access = self.as(MemberAccessExprSyntax.self), access.base == nil,
      access.declName.baseName.text == "shortAndLong"
    {
      guard let long = PropertyName.long(propertyName),
        let short = PropertyName.short(propertyName)
      else { return nil }
      return [long, short]
    }
    if let text = literalText {
      let parts = text.split(separator: " ")
      let names = parts.compactMap { PropertyName(literal: $0) }
      return names.isEmpty || names.count < parts.count ? nil : names
    }
    return name(propertyName: propertyName).map { [$0] }
  }

  /// The value of this expression as a `NameSpecification.Element`.
  private func name(propertyName: String) -> PropertyName? {
    if let text = literalText {
      return PropertyName(literal: text[...])
    }
    if let access = self.as(MemberAccessExprSyntax.self), access.base == nil {
      switch access.declName.baseName.text {
      case "long": return .long(propertyName)
      case "short": return .short(propertyName)
      default: return nil
      }
    }
    guard let call = self.as(FunctionCallExprSyntax.self),
      let function = call.calledExpression.as(MemberAccessExprSyntax.self),
      function.base == nil, call.trailingClosure == nil,
      let first = call.arguments.first, first.label == nil,
      let text = first.expression.literalText, !text.isEmpty
    else { return nil }
    let option = call.arguments.dropFirst().first
    guard call.arguments.count <= 2 else { return nil }

    switch function.declName.baseName.text {
    case "customLong":
      guard let option else { return PropertyName(kind: .long, text: text) }
      guard option.label?.text == "withSingleDash",
        let value = option.expression.as(BooleanLiteralExprSyntax.self)
      else { return nil }
      let isSingle = value.literal.tokenKind == .keyword(.true)
      return PropertyName(
        kind: isSingle ? .longWithSingleDash : .long, text: text)
    case "customShort":
      // `allowingJoined` doesn't change what the name matches.
      guard text.count == 1,
        option.map({ $0.label?.text == "allowingJoined" })
          ?? true
      else { return nil }
      return PropertyName(kind: .short, text: text)
    default:
      return nil
    }
  }

  /// The value of a string literal without interpolations.
  private var literalText: String? {
    self.as(StringLiteralExprSyntax.self)?.representedLiteralValue
  }
}

extension PropertyName {
  /// The name that `.long` is for a property, if its name is ASCII.
  static func long(_ propertyName: String) -> PropertyName? {
    kebabCased(propertyName).map { PropertyName(kind: .long, text: $0) }
  }

  /// The name that `.short` is for a property.
  static func short(_ propertyName: String) -> PropertyName? {
    propertyName.first.map { PropertyName(kind: .short, text: String($0)) }
  }

  /// A name written with its dashes, or `nil` if the library refuses it.
  init?(literal: Substring) {
    let name = literal.drop(while: { $0 == "-" })
    let dashCount = literal.count - name.count
    guard !name.isEmpty,
      name.allSatisfy({
        $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_")
      })
    else { return nil }
    switch dashCount {
    case 1 where name.count == 1: self.kind = .short
    case 1: self.kind = .longWithSingleDash
    case 2: self.kind = .long
    default: return nil
    }
    self.text = String(name)
  }

  /// Splits a camel-case name into lowercase words with dashes between them.
  ///
  /// This has to give the same result as the library's
  /// `convertedToSnakeCase(separator:)`.
  private static func kebabCased(_ name: String) -> String? {
    let input = Array(name.utf8)
    guard !input.isEmpty, input.allSatisfy({ $0 < 0x80 }) else { return nil }
    func isUppercase(_ index: Int) -> Bool {
      index < input.count && (0x41...0x5A).contains(input[index])
    }
    func isLowercase(_ index: Int) -> Bool {
      index < input.count && (0x61...0x7A).contains(input[index])
    }

    var result: [UInt8] = []
    var separatesOnUppercase = true
    for (index, byte) in input.enumerated() {
      if isUppercase(index) {
        if separatesOnUppercase && !result.isEmpty {
          result.append(UInt8(ascii: "-"))
        }
        // The last of several uppercase letters begins the next word, like the
        // "S" in "URLSession".
        separatesOnUppercase = isUppercase(index + 1) && isLowercase(index + 2)
        result.append(byte | 0x20)
      } else {
        separatesOnUppercase = byte != UInt8(ascii: "-")
        result.append(byte)
      }
    }
    return String(decoding: result, as: UTF8.self)
  }
}
#endif
