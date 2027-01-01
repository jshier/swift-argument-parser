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

// A type's properties are found by reflecting an instance and set by decoding
// a new one. Both are slow, above all the first time a process does them: the
// runtime has to look up each property's type and conformances and make the
// generic types that decoding needs. A type that implements the requirements
// below, as the `DirectParsing` macro does, hands over its properties itself.
// Types that don't are parsed only with the package's `DynamicParsing` trait.

// A program in which every command and option group hands over its properties
// needs neither reflection nor a decoder, and this library has them only with
// the package's `DynamicParsing` and `Codable` traits. Without them, a program
// imports a third fewer of the standard library's symbols, all of which are
// looked up each time it's launched.
#if Codable
/// What a parsable type or property conforms to so that it can be decoded.
public typealias _ParsableDecodable = Decodable
#else
/// What a parsable type or property conforms to so that it can be decoded:
/// nothing, without the package's `Codable` trait.
public typealias _ParsableDecodable = Any
#endif

/// Collects the definitions of a type's properties (experimental).
public struct _PropertyDescriber {
  var arguments: ArgumentSet
  let path: [String]

  /// Whether this type's definitions wait until the input names them.
  private var defersDefinitions = false

  init(arguments: ArgumentSet, path: [String]) {
    self.arguments = arguments
    self.path = path
  }

  // The properties are passed `inout` because that doesn't copy them. Copying
  // one takes its type's metadata, which nothing else here needs, and which is
  // slow to make the first time.

  @usableFromInline
  mutating func append(_ name: String, _ definition: PropertyDefinition) {
    definition.append(InputKey(property: name, path: path), &arguments)
  }

  /// Prepares for the given number of properties.
  public mutating func expectProperties(_ count: Int) {
    // Making definitions wait costs the same the first time however many there
    // are, which a few of them don't make up for.
    if let context = arguments.context, context.defersDefinitions,
      count >= 8 || !context.deferred.isEmpty
    {
      defersDefinitions = true
      if context.deferred.isEmpty { context.deferred.reserveCapacity(count) }
    } else if arguments.content.isEmpty {
      arguments.content.reserveCapacity(count)
    }
  }

  /// Adds an option's definition.
  @inlinable
  public mutating func describe<Value>(
    _ name: String, _ property: inout Option<Value>
  ) {
    guard case .definition(let definition) = property._parsedValue else {
      return
    }
    append(name, definition)
  }

  /// Adds an option's definition, which can wait until its name is used.
  @inlinable
  public mutating func describe<Value>(
    _ name: String, _ property: inout Option<Value>, long: String?,
    short: Character?
  ) {
    guard case .definition(let definition) = property._parsedValue else {
      return
    }
    append(name, definition, long: long, short: short)
  }

  /// Adds a flag's definition, which can wait until its name is used.
  @inlinable
  public mutating func describe(
    _ name: String, _ property: inout Flag<Bool>, long: String?,
    short: Character?
  ) {
    guard case .definition(let definition) = property._parsedValue else {
      return
    }
    append(name, definition, long: long, short: short)
  }

  /// Accepts a property whose wrapper is only named like an option's or a
  /// flag's, and isn't parsed.
  public mutating func describe<Property>(
    _ name: String, _ property: inout Property, long: String?,
    short: Character?
  ) {}

  @usableFromInline
  mutating func append(
    _ name: String, _ definition: PropertyDefinition, long: String?,
    short: Character?
  ) {
    guard defersDefinitions, let context = arguments.context else {
      append(name, definition)
      return
    }
    context.deferred.append(
      DeferredDefinition(
        long: long, short: short, key: InputKey(property: name, path: path),
        appendDefinition: definition.append, position: arguments.content.count))
  }

  /// Adds an argument's definition.
  @inlinable
  public mutating func describe<Value>(
    _ name: String, _ property: inout Argument<Value>
  ) {
    guard case .definition(let definition) = property._parsedValue else {
      return
    }
    append(name, definition)
  }

  /// Adds a flag's definitions.
  @inlinable
  public mutating func describe<Value>(
    _ name: String, _ property: inout Flag<Value>
  ) {
    guard case .definition(let definition) = property._parsedValue else {
      return
    }
    append(name, definition)
  }

  /// Adds the definitions of an option group's properties.
  public mutating func describe<Value>(
    _ name: String, _ property: inout OptionGroup<Value>
  ) {
    if case .definition(let definition) = property._parsedValue {
      append(name, definition)
    }
    // Keep the group's own instance, for decoding.
    if let instance = arguments.context?.describedInstance as? Value {
      property = OptionGroup(_parsedValue: .value(instance))
    }
  }

  /// Accepts a parent command, which has no definitions.
  public mutating func describe<Value>(
    _ name: String, _ property: inout ParentCommand<Value>
  ) {}

  /// Accepts a property with any other wrapper, which isn't parsed.
  public mutating func describe<Property>(
    _ name: String, _ property: inout Property
  ) {}
}

/// Gives a type's properties their parsed values (experimental).
public struct _PropertyDecoder {
  let decoder: ArgumentDecoder
  let path: [String]

  /// Returns a property's parsed value, or its initial one if its definition
  /// was deferred and never needed.
  @usableFromInline
  func value(
    _ name: String, _ definition: PropertyDefinition?
  ) -> Any? {
    let key = InputKey(property: name, path: path)
    if let element = decoder.element(forKey: key) { return element.value }
    return definition.flatMap {
      decoder.initialValues.initialValue(from: $0.append, key)
    }
  }

  @usableFromInline
  func missingValueError(_ name: String) -> any Error {
    ParserError.noValue(forKey: InputKey(property: name, path: path))
  }

  @inlinable
  func decode<Value>(
    _ name: String, into property: inout Parsed<Value>
  ) throws {
    var definition: PropertyDefinition?
    if case .definition(let closure) = property { definition = closure }
    // Without a value, this gives an optional's `nil`.
    guard let value = value(name, definition) as? Value else {
      throw missingValueError(name)
    }
    property = .value(value)
  }

  /// Sets an option to its parsed value.
  @inlinable
  public func decode<Value>(
    _ name: String, into property: inout Option<Value>
  ) throws {
    try decode(name, into: &property._parsedValue)
  }

  /// Sets an argument to its parsed value.
  @inlinable
  public func decode<Value>(
    _ name: String, into property: inout Argument<Value>
  ) throws {
    try decode(name, into: &property._parsedValue)
  }

  /// Sets a flag to its parsed value.
  @inlinable
  public func decode<Value>(
    _ name: String, into property: inout Flag<Value>
  ) throws {
    try decode(name, into: &property._parsedValue)
  }

  /// Sets an option group to its parsed value, or to the one an earlier
  /// command has, and validates it.
  public func decode<Value>(
    _ name: String, into property: inout OptionGroup<Value>
  ) throws {
    let key = InputKey(property: name, path: path)
    var instance: Value?
    if case .value(let value) = property._parsedValue { instance = value }
    property = try OptionGroup(decoder: decoder) {
      try Value.decoded(from: decoder, key: key, instance: instance)
    }
  }

  /// Sets a parent command to the one that was parsed before this one.
  public func decode<Value>(
    _ name: String, into property: inout ParentCommand<Value>
  ) throws {
    guard let value = decoder.previousValue(Value.self) else {
      throw ParserError.notParentCommand("\(Value.self)")
    }
    property = ParentCommand(_parsedValue: .value(value))
  }

  /// Leaves a property with any other wrapper as `init()` set it.
  public func decode<Property>(
    _ name: String, into property: inout Property
  ) throws {}
}

#if DynamicParsing
extension ParsableArguments {
  public static var _handsOverProperties: Bool { false }

  public mutating func _describeProperties(
    to describer: inout _PropertyDescriber
  ) {}

  public mutating func _decodeProperties(from decoder: _PropertyDecoder) throws
  {}
}
#else
// These are here for what the compiler then says about a type that doesn't
// have its own.
extension ParsableArguments {
  @available(
    *, unavailable,
    message:
      "attach '@DirectParsing' (ArgumentParserMacros) to the type, or enable swift-argument-parser's 'DynamicParsing' trait"
  )
  public static var _handsOverProperties: Bool { false }

  @available(
    *, unavailable,
    message:
      "attach '@DirectParsing' (ArgumentParserMacros) to the type, or enable swift-argument-parser's 'DynamicParsing' trait"
  )
  public mutating func _describeProperties(
    to describer: inout _PropertyDescriber
  ) {}

  @available(
    *, unavailable,
    message:
      "attach '@DirectParsing' (ArgumentParserMacros) to the type, or enable swift-argument-parser's 'DynamicParsing' trait"
  )
  public mutating func _decodeProperties(from decoder: _PropertyDecoder) throws
  {}
}
#endif

extension ParsableArguments {
  /// Creates an instance from parsed values.
  ///
  /// - Parameters:
  ///   - decoder: The decoder that holds the values.
  ///   - key: The key of the property that holds the instance, or `nil` for a
  ///     command.
  ///   - instance: An instance whose properties have only been described.
  /// - Returns: The new instance.
  /// - Throws: If a value is missing or an option group isn't valid.
  static func decoded(
    from decoder: ArgumentDecoder, key: InputKey? = nil,
    instance: ParsableArguments? = nil
  ) throws -> Self {
    #if DynamicParsing
    guard _handsOverProperties else {
      guard let key else { return try Self(from: decoder) }
      return try Self(from: SingleValueDecoder(underlying: decoder, key: key))
    }
    #endif
    var instance = instance as? Self ?? Self()
    try instance._decodeProperties(
      from: _PropertyDecoder(decoder: decoder, path: key?.fullPath ?? []))
    return instance
  }
}
