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

/// What making an argument set needs besides its definitions.
///
/// Most sets don't need one. It's a class so that they don't pay for it: a
/// set that held any of this itself would be larger to copy, and would need
/// types that are slow to make the first time.
final class ArgumentSetContext {
  // MARK: Describing a whole tool

  /// Whether to make each option group once and use it for every command.
  ///
  /// Describing a tree needs every command's set, and its commands usually
  /// have the same option groups.
  var sharesDefinitions = false

  private var shared:
    [(
      type: ParsableArguments.Type, path: [String],
      definitions: [ArgumentDefinition]
    )] = []

  func definitions(
    of type: ParsableArguments.Type, path: [String]
  ) -> [ArgumentDefinition]? {
    shared.first(where: { $0.type == type && $0.path == path })?.definitions
  }

  func save(
    _ definitions: [ArgumentDefinition], of type: ParsableArguments.Type,
    path: [String]
  ) {
    shared.append((type, path, definitions))
  }

  // MARK: Parsing a type that hands over its properties

  /// Whether definitions can wait until the input names them.
  ///
  /// Only parsing can do without the ones that aren't used.
  var defersDefinitions = false

  /// The definitions that wait.
  var deferred: [DeferredDefinition] = []

  /// The instance that handed over its properties last, which can be given
  /// the parsed values instead of a new one.
  var describedInstance: ParsableArguments?

  // MARK: Reading an initial value

  fileprivate var takesInitialValue = false
  fileprivate var initialValue: Any?

  /// Returns the value that a property has if the input doesn't give it one,
  /// from the closure that would make its definition.
  func initialValue(
    from appendDefinition: (InputKey, inout ArgumentSet) -> Void,
    _ key: InputKey
  ) -> Any? {
    var set = ArgumentSet()
    set.context = self
    takesInitialValue = true
    initialValue = nil
    appendDefinition(key, &set)
    return initialValue
  }
}

extension ArgumentSet {
  /// Takes a property's initial value if that's all that's needed of it.
  ///
  /// - Returns: `true` if there's no need to make the property's definition.
  func takesInitialValue(_ value: @autoclosure () -> Any?) -> Bool {
    guard let context, context.takesInitialValue else { return false }
    context.initialValue = value()
    return true
  }
}

/// An option or flag whose names are known, and how to make its definition.
struct DeferredDefinition {
  let long: String?
  let short: Character?
  let key: InputKey
  let appendDefinition: (InputKey, inout ArgumentSet) -> Void

  /// The number of definitions made before this one, which come first if they
  /// have the same name.
  let position: Int

  var names: [Name] {
    var names: [Name] = []
    if let long { names.append(.long(long)) }
    if let short { names.append(.short(short)) }
    return names
  }

  /// Whether this has the name that the user typed.
  func matches(_ name: Name) -> Bool {
    switch name {
    case .long(let name): return name == long
    case .short(let name, _): return name == short
    case .longWithSingleDash: return false
    }
  }

  func makeDefinition() -> ArgumentDefinition {
    var set = ArgumentSet()
    appendDefinition(key, &set)
    let definition = set.content[0]
    assert(
      set.content.count == 1
        && Set(definition.names.map(\.nameToMatch)) == Set(names),
      "The names of '\(key)' differ from its definition's")
    return definition
  }
}
