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

// Direct parsing, for types with the `@DirectParsing` macro.
//
// Without the macro, a command's arguments are found by reflecting an instance,
// defined all at once, and stored by decoding another instance. The macro
// generates a visit of each property instead (`_visitProperty(at:_:)`), and
// a lookup of the names it can read from the source (`_propertyIndex(_:_:)`).
// That lets the parser use one instance from start to end, and define only the
// arguments that the command line names: the others only need their default
// values, which `Parsed` holds beside the definition.

/// The kinds of names that `_propertyIndex(_:_:)` looks up.
@frozen public enum _PropertyNameKind: Sendable {
  case long
  case short
  case longWithSingleDash
}

extension ParsableArguments {
  /// Negative, for a type that's reflected and decoded.
  public static var _propertyCount: Int { -1 }

  public static func _propertyIndex(
    _ kind: _PropertyNameKind, _ name: String
  ) -> Int? { nil }

  public mutating func _visitProperty(
    at index: Int, _ visitor: inout _PropertyVisitor
  ) throws {}

  /// `true` if this type has the members that `@DirectParsing` generates.
  static var parsesDirectly: Bool { _propertyCount >= 0 }

  static func propertyIndex(named name: Name) -> Int? {
    switch name {
    case .long(let name):
      return _propertyIndex(.long, name)
    case .short(let name, _):
      return _propertyIndex(.short, String(name))
    case .longWithSingleDash(let name):
      return _propertyIndex(.longWithSingleDash, name)
    }
  }
}

/// Does one of the parser's jobs with each property it's shown.
///
/// Only the code that `@DirectParsing` generates calls its public methods.
public struct _PropertyVisitor {
  enum Purpose {
    /// Defines every argument.
    case define
    /// Makes the values of option groups that parse directly, so that later
    /// visits can enter them, and defines the arguments of the others, but not
    /// the positional ones, which have to be in order with all others.
    case open
    /// Defines the positional arguments.
    case definePositionals
    /// Defines the options and flags whose names aren't known to
    /// `_propertyIndex(_:_:)`.
    case defineUnknown
    /// Defines the option or flag with a name, if the name is known.
    case find(Name)
    /// Stores the parsed or default values.
    case store(ArgumentDecoder)
  }

  var purpose: Purpose
  /// The key of the option group that's being visited.
  var parent: InputKey?
  /// The arguments defined so far, one set for each property.
  var sets: [ArgumentSet] = []
  /// `true` once `open` has left out positional arguments.
  private(set) var hasPostponedPositionals = false
  /// Gives the initial value of a property without a wrapper.
  fileprivate var unparsedValue: (String) -> Any? = { _ in nil }

  init(_ purpose: Purpose, parent: InputKey? = nil) {
    self.purpose = purpose
    self.parent = parent
  }

  public mutating func visit<Value>(
    _ option: inout Option<Value>, _ name: String, isNameKnown: Bool
  ) throws {
    try visitNamed(&option, name, isNameKnown: isNameKnown)
  }

  public mutating func visit<Value>(
    _ flag: inout Flag<Value>, _ name: String, isNameKnown: Bool
  ) throws {
    try visitNamed(&flag, name, isNameKnown: isNameKnown)
  }

  public mutating func visit<Value>(
    _ argument: inout Argument<Value>, _ name: String
  ) throws {
    switch purpose {
    case .define, .definePositionals:
      sets.append(argument.argumentSet(for: key(name)))
    case .store(let decoder):
      try store(&argument, key(name), from: decoder)
    case .open, .defineUnknown, .find:
      break
    }
  }

  public mutating func visit<Value>(
    _ group: inout OptionGroup<Value>, _ name: String
  ) throws {
    switch purpose {
    case .define:
      sets.append(group.argumentSet(for: key(name)))
    case .open:
      guard Value.parsesDirectly else {
        let arguments = group.argumentSet(for: key(name))
        let others = arguments.filter { !$0.isPositional }
        if others.count < arguments.count { hasPostponedPositionals = true }
        sets.append(ArgumentSet(others))
        return
      }
      group._opened = Value()
      try enter(&group, name)
    case .definePositionals where !Value.parsesDirectly:
      sets.append(
        ArgumentSet(
          group.argumentSet(for: key(name)).filter { $0.isPositional }))
    case .definePositionals, .defineUnknown, .find:
      try enter(&group, name)
    case .store(let decoder):
      try store(&group, name, from: decoder)
    }
  }

  public mutating func visit<Value>(
    _ command: inout ParentCommand<Value>, _ name: String
  ) throws {
    switch purpose {
    case .define:
      sets.append(command.argumentSet(for: key(name)))
    case .store(let decoder):
      guard let previous = decoder.previousValue(Value.self) else {
        throw ParserError.notParentCommand("\(Value.self)")
      }
      command = ParentCommand(_parsedValue: .value(previous))
    case .open, .definePositionals, .defineUnknown, .find:
      break
    }
  }

  /// Visits a property without one of this library's wrappers.
  public mutating func visit(unparsed name: String) {
    // Its value is already the one from the type's initializer. Only a command
    // that's decoded needs it.
    guard case .define = purpose else { return }
    sets.append(
      ArgumentSet(
        ArgumentDefinition(
          unparsedKey: name, default: unparsedValue(name), parent: parent)))
  }
}

extension _PropertyVisitor {
  mutating func visitAll<Arguments: ParsableArguments>(
    _ arguments: inout Arguments
  ) throws {
    if case .find(let name) = purpose {
      if let index = Arguments.propertyIndex(named: name) {
        purpose = .define
        defer { purpose = .find(name) }
        try arguments._visitProperty(at: index, &self)
        return
      }
      // The name might be one of an option group's.
      for index in 0..<Arguments._propertyCount where sets.isEmpty {
        try arguments._visitProperty(at: index, &self)
      }
      return
    }
    for index in 0..<Arguments._propertyCount {
      try arguments._visitProperty(at: index, &self)
    }
  }

  private func key(_ name: String) -> InputKey {
    InputKey(name: name, parent: parent)
  }

  private mutating func visitNamed<Wrapper: ParsedWrapper>(
    _ property: inout Wrapper, _ name: String, isNameKnown: Bool
  ) throws {
    switch purpose {
    case .define:
      sets.append(property.argumentSet(for: key(name)))
    case .defineUnknown:
      guard !isNameKnown else { return }
      sets.append(property.argumentSet(for: key(name)))
    case .store(let decoder):
      try store(&property, key(name), from: decoder)
    case .open, .definePositionals, .find:
      break
    }
  }

  /// Visits the properties of an option group, if its value has been made.
  private mutating func enter<Value>(
    _ group: inout OptionGroup<Value>, _ name: String
  ) throws {
    guard group._opened != nil else { return }
    let outer = parent
    parent = key(name)
    defer { parent = outer }
    // swift-format-ignore: NeverForceUnwrap
    // Checked above. This changes the value in place.
    try visitAll(&group._opened!)
  }

  private func store<Wrapper: ParsedWrapper>(
    _ property: inout Wrapper, _ key: InputKey, from decoder: ArgumentDecoder
  ) throws {
    // An argument without an element wasn't defined, so it isn't on the command
    // line.
    if let element = decoder.element(forKey: key) {
      guard let value = element.value as? Wrapper.Value else {
        throw ParserError.noValue(forKey: key)
      }
      property = Wrapper(_parsedValue: .value(value))
    } else if case .definition(_, let initial?) = property._parsedValue {
      property = Wrapper(_parsedValue: .value(initial))
    } else if let none = (nil as Any?) as? Wrapper.Value {
      property = Wrapper(_parsedValue: .value(none))
    } else {
      throw ParserError.noValue(forKey: key)
    }
  }

  private mutating func store<Value>(
    _ group: inout OptionGroup<Value>, _ name: String,
    from decoder: ArgumentDecoder
  ) throws {
    if let previous = decoder.previousValue(Value.self) {
      group = OptionGroup(_parsedValue: .value(previous))
    } else if group._opened != nil {
      try enter(&group, name)
      // swift-format-ignore: NeverForceUnwrap
      // Checked above.
      let value = group._opened!
      group = OptionGroup(_parsedValue: .value(value))
      decoder.previouslyDecoded.append(
        DecodedArguments(type: Value.self, value: value))
    } else {
      // This validates the group too.
      let key = key(name)
      group = try OptionGroup(
        from: SingleValueDecoder(
          userInfo: decoder.userInfo, underlying: decoder,
          codingPath: key.fullPath.map(PropertyKey.init), key: key,
          parsedElement: nil))
      return
    }

    do {
      try group.wrappedValue.validate()
    } catch {
      throw ParserError.userValidationError(error)
    }
  }
}

/// A coding key for an option group in a directly parsed type.
private struct PropertyKey: CodingKey {
  var stringValue: String
  var intValue: Int? { nil }

  init(_ name: String) { self.stringValue = name }
  init?(stringValue: String) { self.stringValue = stringValue }
  init?(intValue: Int) { nil }
}

extension ArgumentSet {
  /// Defines all arguments of a type that parses directly.
  static func defining<Arguments: ParsableArguments>(
    _ type: Arguments.Type, parent: InputKey?
  ) -> [ArgumentSet] {
    var visitor = _PropertyVisitor(.define, parent: parent)
    var arguments = Arguments()
    if parent != nil {
      let initial = arguments
      visitor.unparsedValue = { name in
        Mirror(reflecting: initial).children.first { $0.label == name }
          .flatMap { nilOrValue($0.value) }
      }
    }
    // Only storing values throws.
    try? visitor.visitAll(&arguments)
    return visitor.sets
  }

  /// Defines the positional arguments of a type that parses directly, and all
  /// arguments of its option groups that don't.
  static func definingPositionals<Arguments: ParsableArguments>(
    _ type: Arguments.Type
  ) -> ArgumentSet {
    var visitor = _PropertyVisitor(.open)
    var arguments = Arguments()
    // Only storing values throws.
    try? visitor.visitAll(&arguments)
    visitor.purpose = .definePositionals
    try? visitor.visitAll(&arguments)
    return ArgumentSet(sets: visitor.sets)
  }
}
