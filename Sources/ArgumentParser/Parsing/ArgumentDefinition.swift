//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Argument Parser open source project
//
// Copyright (c) 2020 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//

struct ArgumentDefinition {
  /// A closure that modifies a `ParsedValues` instance to include this
  /// argument's value.
  enum Update {
    typealias Nullary = (InputOrigin, Name?, inout ParsedValues) throws -> Void
    typealias Unary = (InputOrigin, Name?, String, inout ParsedValues) throws ->
      Void

    /// An argument that gets its value solely from its presence.
    case nullary(Nullary)

    /// An argument that takes a string as its value.
    case unary(Unary)

    /// An argument that can work as both a flag (nullary) and option (unary).
    /// When no value follows, uses nullaryHandler. When a value is available, uses unaryHandler.
    case optionalUnary(nullaryHandler: Nullary, unaryHandler: Unary)
  }

  /// The value an argument has before any input is parsed.
  enum Initial {
    /// The argument has no element among the parsed values until it's given.
    case unset

    /// The argument starts with this value, `nil` if it's required.
    ///
    /// `isPropertyDefault` marks a value that the property already has, which
    /// is never decoded.
    case value(Any?, isPropertyDefault: Bool = false)
  }

  enum Kind {
    /// An option or flag, with a name and an optional value.
    case named([Name])

    /// A positional argument.
    case positional

    /// A pseudo-argument that takes its value from a property's default value
    /// instead of from command-line arguments.
    case `default`
  }

  struct Help {
    /// Not an `OptionSet`: one conformance to it and to `SetAlgebra` names 30
    /// symbols of the standard library, each of which a program looks up when
    /// it's launched.
    struct Options {
      var isOptional = false
      var isRepeating = false

      static var none: Options { Options() }
      static var isOptional: Options { Options(isOptional: true) }
      static var isRepeating: Options { Options(isRepeating: true) }
    }

    /// Where the description of an argument's default value comes from.
    ///
    /// Only help shows it, so it's made when it's read.
    enum DefaultValue {
      case text(String)

      /// A value that's described as `String(describing:)` does.
      case describing(Any)

      case deferred(() -> String?)

      /// An argument's initial value, which its container describes.
      case initial(
        Any, any ArgumentDefinitionContainerExpressibleByArgument.Type)
    }

    var options: Options
    var key: InputKey
    var isComposite: Bool
    var abstract: String
    var valueName: String
    var visibility: ArgumentVisibility
    var parentTitle: String

    /// The type of the argument's values, if it can describe them.
    var valueType: (any ExpressibleByArgument.Type)?

    private var defaultValueSource: DefaultValue?
    private var discussionText: String?
    private var discussionType: (any ExpressibleByArgument.Type)?

    // Every parse makes these definitions, and only help reads the rest, so
    // it's computed from the types and values above.

    var defaultValue: String? {
      switch defaultValueSource {
      case nil: return nil
      case .text(let text): return text
      case .describing(let value): return String(describing: value)
      case .deferred(let description): return description()
      case .initial(let value, let container):
        return container.defaultValueDescription(erased: value)
      }
    }

    var allValueStrings: [String] {
      valueType?.allValueStrings ?? []
    }

    var discussion: ArgumentDiscussion? {
      ArgumentDiscussion(discussionText, discussionType)
    }

    init(
      options: Options,
      help: ArgumentHelp?,
      defaultValue: DefaultValue? = nil,
      valueType: (any ExpressibleByArgument.Type)? = nil,
      key: InputKey,
      isComposite: Bool
    ) {
      self.options = options
      self.defaultValueSource = defaultValue
      self.key = key
      self.valueType = valueType
      self.isComposite = isComposite
      self.abstract = help?.abstract ?? ""
      self.discussionText = help?.discussion
      self.discussionType = help?.argumentType
      self.valueName = help?.valueName ?? ""
      self.visibility = help?.visibility ?? .default
      self.parentTitle = ""
    }
  }

  /// This folds the public `ArrayParsingStrategy` and `SingleValueParsingStrategy`
  /// into a single enum.
  enum ParsingStrategy {
    /// Expect the next `SplitArguments.Element` to be a value and parse it.
    /// Will fail if the next input is an option.
    case `default`
    /// Parse the next `SplitArguments.Element.value`
    case scanningForValue
    /// Parse the next `SplitArguments.Element` as a value, regardless of its type.
    case unconditional
    /// Parse multiple `SplitArguments.Element.value` up to the next non-`.value`
    case upToNextOption
    /// Parse all remaining `SplitArguments.Element` as values, regardless of its type.
    case allRemainingInput
    /// Collect all the elements after the terminator, preventing them from
    /// appearing in any other position.
    case postTerminator
    /// Collect all unused inputs once recognized arguments/options/flags have
    /// been parsed.
    case allUnrecognized
  }

  var kind: Kind
  var help: Help
  var parsingStrategy: ParsingStrategy
  var update: Update
  var initial: Initial

  /// The completion the argument was declared with, if any.
  private var declaredCompletion: CompletionKind?

  var completion: CompletionKind {
    declaredCompletion ?? help.valueType?.defaultCompletionKind ?? .default
  }

  var names: [Name] {
    switch kind {
    case .named(let n): return n
    case .positional, .default: return []
    }
  }

  var valueName: String {
    help.valueName.mapEmpty {
      names.preferredName?.valueString
        ?? help.key.name.convertedToSnakeCase(separator: "-")
    }
  }

  init(
    kind: Kind,
    help: Help,
    completion: CompletionKind? = nil,
    parsingStrategy: ParsingStrategy = .default,
    update: Update,
    initial: Initial = .unset
  ) {
    if case (.positional, .nullary) = (kind, update) {
      preconditionFailure("Can't create a nullary positional argument.")
    }
    if case (.positional, .optionalUnary) = (kind, update) {
      preconditionFailure("Can't create an optionalUnary positional argument.")
    }

    self.kind = kind
    self.help = help
    self.declaredCompletion = completion
    self.parsingStrategy = parsingStrategy
    self.update = update
    self.initial = initial
  }
}

extension ArgumentDefinition {
  /// Gives the argument its initial value, attributed to `origin`.
  func setInitialValue(
    origin: InputOrigin, into parsedValues: inout ParsedValues
  ) {
    switch initial {
    case .unset:
      break
    case .value(let value, let isPropertyDefault):
      parsedValues.set(
        value, forKey: help.key,
        inputOrigin: isPropertyDefault
          ? InputOrigin(element: .defaultValue) : origin)
    }
  }
}

extension ArgumentDefinition: CustomDebugStringConvertible {
  var debugDescription: String {
    switch (kind, update) {
    case (.named(let names), .nullary):
      return
        names
        .map { $0.synopsisString }
        .joined(separator: ",")
    case (.named(let names), .unary):
      return
        names
        .map { $0.synopsisString }
        .joined(separator: ",")
        + " <\(valueName)>"
    case (.named(let names), .optionalUnary):
      return
        names
        .map { $0.synopsisString }
        .joined(separator: ",")
        + " [<\(valueName)>]"  // Optional value syntax
    case (.positional, _):
      return "<\(valueName)>"
    case (.default, _):
      return ""
    }
  }
}

extension ArgumentDefinition {
  var optional: ArgumentDefinition {
    var result = self
    result.help.options.isOptional = true
    return result
  }

  var nonOptional: ArgumentDefinition {
    var result = self
    result.help.options.isOptional = false
    return result
  }
}

extension ArgumentDefinition {
  var isPositional: Bool {
    if case .positional = kind {
      return true
    }
    return false
  }

  var isRepeatingPositional: Bool {
    isPositional && help.options.isRepeating
  }

  var isNullary: Bool {
    switch update {
    case .nullary:
      return true
    case .optionalUnary:
      return true  // Can behave as nullary
    case .unary:
      return false
    }
  }

  var allowsJoinedValue: Bool {
    names.contains(where: { $0.allowsJoined })
  }
}

extension ArgumentDefinition.Kind {
  static func name(key: InputKey, specification: NameSpecification)
    -> ArgumentDefinition.Kind
  {
    let names = specification.makeNames(key)
    return ArgumentDefinition.Kind.named(names)
  }
}

// MARK: - Common @Argument, @Option, Unparsed Initializer Path
extension ArgumentDefinition {
  // MARK: Unparsed Keys
  /// Creates an argument definition for a property that isn't parsed from the
  /// command line.
  ///
  /// This initializer is used for any property defined on a `ParsableArguments`
  /// type that isn't decorated with one of ArgumentParser's property wrappers.
  init(unparsedKey key: InputKey, default defaultValue: Any?) {
    self.init(
      kind: .default,
      help: Help(
        options: defaultValue != nil ? .isOptional : .none,
        help: .private,
        key: key,
        isComposite: false),
      update: .unary({ (origin, name, valueString, _) in
        throw ParserError.unableToParseValue(
          origin, name, valueString, forKey: key, originalError: nil)
      }),
      initial: .value(defaultValue, isPropertyDefault: true))
  }

  init<Container>(
    container: Container.Type,
    key: InputKey,
    kind: ArgumentDefinition.Kind,
    help: ArgumentHelp?,
    parsingStrategy: ParsingStrategy,
    initial: Container.Initial?,
    completion: CompletionKind?
  ) where Container: ArgumentDefinitionContainerExpressibleByArgument {
    self.init(
      container: Container.self,
      key: key,
      kind: kind,
      help: help,
      defaultValue: initial.map { .initial($0, Container.self) },
      valueType: Container.Contained.self,
      parsingStrategy: parsingStrategy,
      update: { (origin, name, valueString, parsedValues) in
        guard let value = Container.Contained(argument: valueString) else {
          throw ParserError.unableToParseValue(
            origin, name, valueString, forKey: key, originalError: nil)
        }
        Container.update(
          parsedValues: &parsedValues, value: value, key: key, origin: origin)
      },
      initial: initial,
      completion: completion)
  }

  init<Container>(
    container: Container.Type,
    key: InputKey,
    kind: ArgumentDefinition.Kind,
    help: ArgumentHelp?,
    parsingStrategy: ParsingStrategy,
    transform: @escaping (String) throws -> Container.Contained,
    initial: Container.Initial?,
    completion: CompletionKind?
  ) where Container: ArgumentDefinitionContainer {
    self.init(
      container: Container.self,
      key: key,
      kind: kind,
      help: help,
      defaultValue: nil,
      valueType: nil,
      parsingStrategy: parsingStrategy,
      update: { (origin, name, valueString, parsedValues) in
        let value: Container.Contained
        do {
          value = try transform(valueString)
        } catch {
          throw ParserError.unableToParseValue(
            origin, name, valueString, forKey: key, originalError: error)
        }
        Container.update(
          parsedValues: &parsedValues, value: value, key: key, origin: origin)
      },
      initial: initial,
      completion: completion)
  }

  private init<Container>(
    container: Container.Type,
    key: InputKey,
    kind: ArgumentDefinition.Kind,
    help: ArgumentHelp?,
    defaultValue: Help.DefaultValue?,
    valueType: (any ExpressibleByArgument.Type)?,
    parsingStrategy: ParsingStrategy,
    update: @escaping Update.Unary,
    initial: Container.Initial?,
    completion: CompletionKind?
  ) where Container: ArgumentDefinitionContainer {
    self.init(
      kind: kind,
      help: Help(
        options: Help.Options(
          isOptional: Container.helpOptions.isOptional || initial != nil,
          isRepeating: Container.helpOptions.isRepeating),
        help: help,
        defaultValue: defaultValue,
        valueType: valueType,
        key: key,
        isComposite: false),
      completion: completion,
      parsingStrategy: parsingStrategy,
      update: .unary(update),
      initial: .value(initial))
  }
}

// MARK: - Abstraction over T, Option<T>, Array<T>
protocol ArgumentDefinitionContainer {
  associatedtype Contained
  associatedtype Initial

  static var helpOptions: ArgumentDefinition.Help.Options { get }
  static func update(
    parsedValues: inout ParsedValues,
    value: Contained,
    key: InputKey,
    origin: InputOrigin)
}

protocol ArgumentDefinitionContainerExpressibleByArgument:
  ArgumentDefinitionContainer
where Contained: ExpressibleByArgument {
  static func defaultValueDescription(_ initial: Initial?) -> String?
}

extension ArgumentDefinitionContainerExpressibleByArgument {
  /// Describes an initial value whose type is known only at run time.
  static func defaultValueDescription(erased initial: Any) -> String? {
    defaultValueDescription(initial as? Initial)
  }
}

enum Bare<T> {}

extension Bare: ArgumentDefinitionContainer {
  typealias Contained = T
  typealias Initial = T

  static var helpOptions: ArgumentDefinition.Help.Options { .none }

  static func update(
    parsedValues: inout ParsedValues,
    value: Contained,
    key: InputKey,
    origin: InputOrigin
  ) {
    parsedValues.set(value, forKey: key, inputOrigin: origin)
  }
}

extension Bare: ArgumentDefinitionContainerExpressibleByArgument
where Contained: ExpressibleByArgument {
  static func defaultValueDescription(_ initial: T?) -> String? {
    guard let initial = initial else { return nil }

    if let initial = initial as? (any CaseIterable & RawRepresentable) {
      return String(describing: initial.rawValue)
    }

    return initial.defaultValueDescription
  }
}

extension Optional: ArgumentDefinitionContainer {
  typealias Contained = Wrapped
  typealias Initial = Wrapped

  static var helpOptions: ArgumentDefinition.Help.Options { .isOptional }

  static func update(
    parsedValues: inout ParsedValues,
    value: Contained,
    key: InputKey,
    origin: InputOrigin
  ) {
    parsedValues.set(value, forKey: key, inputOrigin: origin)
  }
}

extension Optional: ArgumentDefinitionContainerExpressibleByArgument
where Contained: ExpressibleByArgument {
  static func defaultValueDescription(_ initial: Initial?) -> String? {
    guard let initial = initial else { return nil }
    if let initial = initial as? (any CaseIterable & RawRepresentable) {
      return String(describing: initial.rawValue)
    }
    return initial.defaultValueDescription
  }
}

extension Array: ArgumentDefinitionContainer {
  typealias Contained = Element
  typealias Initial = [Element]

  static var helpOptions: ArgumentDefinition.Help.Options { .isRepeating }

  static func update(
    parsedValues: inout ParsedValues,
    value: Element,
    key: InputKey,
    origin: InputOrigin
  ) {
    parsedValues.update(
      forKey: key,
      inputOrigin: origin,
      initial: .init(),
      closure: { $0.append(value) })
  }
}

extension Array: ArgumentDefinitionContainerExpressibleByArgument
where Element: ExpressibleByArgument {
  static func defaultValueDescription(_ initial: [Element]?) -> String? {
    guard let initial = initial else { return nil }
    guard !initial.isEmpty else { return nil }
    return initial
      .lazy
      .map { element in
        if let element = element as? (any CaseIterable & RawRepresentable) {
          return String(describing: element.rawValue)
        }
        return element.defaultValueDescription
      }
      .joined(separator: ", ")
  }
}
