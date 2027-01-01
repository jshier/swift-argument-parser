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

/// A previously decoded parsable arguments type.
///
/// Because arguments are consumed and decoded the first time they're
/// encountered, we save the decoded instances for using later in the
/// command/subcommand hierarchy.
struct DecodedArguments {
  var type: ParsableArguments.Type
  var value: ParsableArguments

  var commandType: ParsableCommand.Type? {
    type as? ParsableCommand.Type
  }

  /// The value, if it was decoded as a command rather than as an option group.
  ///
  /// This is kept because casting the value looks up its type's conformance,
  /// which the runtime has to search for the first time.
  private(set) var command: ParsableCommand?

  init(type: ParsableArguments.Type, value: ParsableArguments) {
    self.type = type
    self.value = value
  }

  init(type: ParsableCommand.Type, command: ParsableCommand) {
    self.type = type
    self.value = command
    self.command = command
  }
}

/// A decoder that decodes from parsed command-line arguments.
final class ArgumentDecoder {
  init(values: ParsedValues, previouslyDecoded: [DecodedArguments] = []) {
    self.values = values
    self.previouslyDecoded = previouslyDecoded
    self.usedOrigins = InputOrigin()
  }

  private var values: ParsedValues
  var usedOrigins: InputOrigin
  var nextCommandIndex = 0

  /// Reads the initial values of properties without a parsed one.
  private(set) lazy var initialValues = ArgumentSetContext()
  var previouslyDecoded: [DecodedArguments] = []

  #if Codable
  var codingPath: [CodingKey] = []

  var userInfo: [CodingUserInfoKey: Any] = [:]
  #endif
}

extension ArgumentDecoder {
  /// Returns the instance of the given type that was decoded before, if any.
  func previousValue<T>(_ type: T.Type) -> T? {
    previouslyDecoded.first(where: { type == $0.type })?.value as? T
  }

  func saveValue<T: ParsableArguments>(_ value: T, type: T.Type = T.self) {
    previouslyDecoded.append(DecodedArguments(type: type, value: value))
  }

  func element(forKey key: InputKey) -> ParsedValues.Element? {
    guard let element = values.element(forKey: key) else { return nil }
    usedOrigins.formUnion(element.inputOrigin)
    return element
  }
}

// Reading the properties of a type that doesn't hand them over, as its
// synthesized `init(from:)` asks for them.
#if Codable
extension ArgumentDecoder: Decoder {
  func container<K>(keyedBy type: K.Type) throws -> KeyedDecodingContainer<K>
  where K: CodingKey {
    let container = ParsedArgumentsContainer<K>(
      for: self)
    return KeyedDecodingContainer(container)
  }

  func unkeyedContainer() throws -> UnkeyedDecodingContainer {
    throw Error.topLevelHasNoUnkeyedContainer
  }

  func singleValueContainer() throws -> SingleValueDecodingContainer {
    throw Error.topLevelHasNoSingleValueContainer
  }
}

extension ArgumentDecoder {
  enum Error: Swift.Error {
    case topLevelHasNoUnkeyedContainer
    case topLevelHasNoSingleValueContainer
    case singleValueDecoderHasNoContainer
    case wrongKeyType(CodingKey.Type, CodingKey.Type)
  }
}

final class ParsedArgumentsContainer<K>: KeyedDecodingContainerProtocol
where K: CodingKey {
  let decoder: ArgumentDecoder

  /// The decoder of the value whose properties these are; `nil` for a command.
  private let parentPath: [CodingKey]
  private let parentKey: CodingKey?

  /// The strings of `codingPath`, which are the path of every key here.
  private let path: [String]

  var codingPath: [CodingKey] {
    parentKey.map { parentPath + [$0] } ?? parentPath
  }

  /// The decoder given to the last value, to be used again for the next one.
  private var valueDecoder: SingleValueDecoder?

  init(
    for decoder: ArgumentDecoder, parentPath: [CodingKey] = [],
    parentKey: CodingKey? = nil, path: [String] = []
  ) {
    self.decoder = decoder
    self.parentPath = parentPath
    self.parentKey = parentKey
    self.path = path
  }

  var allKeys: [K] {
    fatalError()
  }

  private func inputKey(for key: K) -> InputKey {
    InputKey(codingKey: key, path: path)
  }

  private func element(forKey key: K) -> ParsedValues.Element? {
    decoder.element(forKey: inputKey(for: key))
  }

  /// Returns a decoder for the value of the given key.
  private func valueDecoder(
    forKey key: K, _ inputKey: InputKey, _ parsedElement: ParsedValues.Element?
  ) -> SingleValueDecoder {
    // A value that kept its decoder keeps it to itself.
    if isKnownUniquelyReferenced(&self.valueDecoder), let valueDecoder {
      valueDecoder.codingKey = key
      valueDecoder.key = inputKey
      valueDecoder.parsedElement = parsedElement
      return valueDecoder
    }
    let valueDecoder = SingleValueDecoder(
      underlying: decoder, parentPath: codingPath, codingKey: key,
      key: inputKey, parsedElement: parsedElement)
    self.valueDecoder = valueDecoder
    return valueDecoder
  }

  func contains(_ key: K) -> Bool {
    element(forKey: key) != nil
  }

  func decodeNil(forKey key: K) throws -> Bool {
    element(forKey: key)?.value == nil
  }

  func decode<T>(_ type: T.Type, forKey key: K) throws -> T where T: Decodable {
    let inputKey = inputKey(for: key)
    let parsedElement = decoder.element(forKey: inputKey)
    if let parsedElement = parsedElement,
      parsedElement.inputOrigin.isDefaultValue,
      let rawValue = parsedElement.value
    {
      guard let value = rawValue as? T else {
        throw InternalParseError.wrongType(
          valueRepresentation: "\(rawValue)", forKey: parsedElement.key)
      }
      return value
    }
    return try type.init(
      from: valueDecoder(forKey: key, inputKey, parsedElement))
  }

  func decodeIfPresent<T>(
    _ type: T.Type, forKey key: KeyedDecodingContainer<K>.Key
  ) throws -> T? where T: Decodable {
    let inputKey = inputKey(for: key)
    let parsedElement = decoder.element(forKey: inputKey)
    if let parsedElement = parsedElement,
      parsedElement.inputOrigin.isDefaultValue
    {
      return parsedElement.value as? T
    }
    do {
      return try type.init(
        from: valueDecoder(forKey: key, inputKey, parsedElement))
    } catch let error as ParserError {
      if case .noValue = error {
        return nil
      } else {
        throw error
      }
    }
  }

  func nestedContainer<NestedKey>(keyedBy type: NestedKey.Type, forKey key: K)
    throws -> KeyedDecodingContainer<NestedKey> where NestedKey: CodingKey
  {
    fatalError()
  }

  func nestedUnkeyedContainer(forKey key: K) throws -> UnkeyedDecodingContainer
  {
    fatalError()
  }

  func superDecoder() throws -> Decoder {
    fatalError()
  }

  func superDecoder(forKey key: K) throws -> Decoder {
    fatalError()
  }
}

/// The coding key of a property that's known only by its name.
private struct PropertyCodingKey: CodingKey {
  var stringValue: String
  var intValue: Int? { nil }

  init(stringValue: String) { self.stringValue = stringValue }
  init?(intValue: Int) { nil }
}

/// The decoder given to each property.
///
/// A class, so that passing it as a `Decoder` doesn't allocate each time.
final class SingleValueDecoder: Decoder {
  let underlying: ArgumentDecoder
  private let parentPath: [CodingKey]
  fileprivate var codingKey: CodingKey
  fileprivate(set) var key: InputKey
  fileprivate(set) var parsedElement: ParsedValues.Element?

  var userInfo: [CodingUserInfoKey: Any] { underlying.userInfo }

  var codingPath: [CodingKey] { parentPath + [codingKey] }

  fileprivate init(
    underlying: ArgumentDecoder, parentPath: [CodingKey],
    codingKey: CodingKey, key: InputKey, parsedElement: ParsedValues.Element?
  ) {
    self.underlying = underlying
    self.parentPath = parentPath
    self.codingKey = codingKey
    self.key = key
    self.parsedElement = parsedElement
  }

  /// Creates a decoder for the property with the given key.
  convenience init(underlying: ArgumentDecoder, key: InputKey) {
    self.init(
      underlying: underlying,
      parentPath: key.path.map { PropertyCodingKey(stringValue: $0) },
      codingKey: PropertyCodingKey(stringValue: key.name),
      key: key,
      parsedElement: underlying.element(forKey: key))
  }

  func container<K>(keyedBy type: K.Type) throws -> KeyedDecodingContainer<K>
  where K: CodingKey {
    KeyedDecodingContainer(
      ParsedArgumentsContainer<K>(
        for: underlying, parentPath: parentPath, parentKey: codingKey,
        path: key.fullPath))
  }

  func unkeyedContainer() throws -> UnkeyedDecodingContainer {
    guard let e = parsedElement else {
      var errorPath = codingPath
      guard let last = errorPath.popLast() else {
        preconditionFailure("Expected non-empty coding path")
      }
      throw ParserError.noValue(
        forKey: InputKey(codingKey: last, path: errorPath))
    }
    guard let a = e.value as? [Any] else {
      throw ParserError.invalidState
    }
    return UnkeyedContainer(
      codingPath: codingPath, parsedElement: e, array: ArrayWrapper(a))
  }

  func singleValueContainer() throws -> SingleValueDecodingContainer {
    SingleValueContainer(
      underlying: self, codingPath: codingPath, parsedElement: parsedElement)
  }

  struct SingleValueContainer: SingleValueDecodingContainer {
    var underlying: SingleValueDecoder
    var codingPath: [CodingKey]
    var parsedElement: ParsedValues.Element?

    func decodeNil() -> Bool {
      parsedElement == nil
    }

    func decode<T>(_ type: T.Type) throws -> T where T: Decodable {
      guard let e = parsedElement else {
        var errorPath = codingPath
        guard let last = errorPath.popLast() else {
          preconditionFailure("Expected non-empty coding path")
        }
        throw ParserError.noValue(
          forKey: InputKey(codingKey: last, path: errorPath))
      }
      guard let s = e.value as? T else {
        throw InternalParseError.wrongType(
          valueRepresentation: "nil", forKey: e.key)
      }
      return s
    }
  }

  struct UnkeyedContainer: UnkeyedDecodingContainer {
    var codingPath: [CodingKey]
    var parsedElement: ParsedValues.Element
    var array: ArrayWrapperProtocol

    var count: Int? {
      array.count
    }

    var isAtEnd: Bool {
      array.isAtEnd
    }

    var currentIndex: Int {
      array.currentIndex
    }

    mutating func decodeNil() throws -> Bool {
      false
    }

    mutating func decode<T>(_ type: T.Type) throws -> T where T: Decodable {
      guard let next = array.getNext() else { fatalError() }
      guard let t = next as? T else {
        throw InternalParseError.wrongType(
          valueRepresentation: "\(next)", forKey: parsedElement.key)
      }
      return t
    }

    mutating func nestedContainer<NestedKey>(keyedBy type: NestedKey.Type)
      throws -> KeyedDecodingContainer<NestedKey> where NestedKey: CodingKey
    {
      fatalError()
    }

    mutating func nestedUnkeyedContainer() throws -> UnkeyedDecodingContainer {
      fatalError()
    }

    mutating func superDecoder() throws -> Decoder {
      fatalError()
    }
  }
}

/// A type-erasing wrapper for consuming elements of an array.
protocol ArrayWrapperProtocol {
  var count: Int? { get }
  var isAtEnd: Bool { get }
  var currentIndex: Int { get }
  mutating func getNext() -> Any?
}

struct ArrayWrapper<A>: ArrayWrapperProtocol {
  var base: [A]
  var currentIndex: Int

  init(_ a: [A]) {
    self.base = a
    self.currentIndex = a.startIndex
  }

  var count: Int? {
    base.count
  }

  var isAtEnd: Bool {
    base.endIndex <= currentIndex
  }

  mutating func getNext() -> Any? {
    guard currentIndex < base.endIndex else { return nil }
    let next = base[currentIndex]
    currentIndex += 1
    return next
  }
}
#endif
