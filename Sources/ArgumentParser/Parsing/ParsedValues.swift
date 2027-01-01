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

/// The resulting values after parsing the command-line arguments.
///
/// This is a flat key-value list of values.
struct ParsedValues {
  struct Element {
    var key: InputKey
    var value: Any?
    /// Where in the input that this came from.
    var inputOrigin: InputOrigin
    fileprivate var shouldClearArrayIfParsed = true
  }

  /// These are the parsed key-value pairs, in the order they were first set.
  ///
  /// The definitions set their initial values in order, and decoding reads
  /// them back in the same order, so a value is nearly always beside the one
  /// used before it. Looking there first is quicker than hashing the key.
  private(set) var elements: [Element] = []

  /// The position of the element that was last read or written.
  private var lastUsed = 0

  /// Whether the values being set are the definitions' initial ones.
  private var isSettingInitialValues = false

  /// This is the *original* array of arguments that this was parsed from.
  ///
  /// This is used for error output generation.
  var originalInput: [String]

  /// Any arguments that are captured into an `.allUnrecognized` argument.
  var capturedUnrecognizedArguments = SplitArguments(originalInput: [])

  init(originalInput: [String]) {
    self.originalInput = originalInput
  }
}

extension ParsedValues {
  /// Sets the initial value of every argument in the given set.
  mutating func setInitialValues(of arguments: ArgumentSet) {
    elements.reserveCapacity(arguments.content.count)
    isSettingInitialValues = true
    for index in arguments.content.indices {
      arguments.content[index].setInitialValue(
        origin: InputOrigin(), into: &self)
    }
    isSettingInitialValues = false
  }

  /// Returns the position of the element with the given key, if it has one.
  private mutating func position(ofKey key: InputKey) -> Int? {
    let nearby = lastUsed..<Swift.min(lastUsed + 2, elements.count)
    for index in nearby where elements[index].key == key {
      lastUsed = index
      return index
    }
    // Definitions that share a key, such as the cases of a flag, are adjacent,
    // so an initial value's key is either the last one or new.
    if isSettingInitialValues { return nil }
    guard let index = elements.firstIndex(where: { $0.key == key })
    else { return nil }
    lastUsed = index
    return index
  }

  private mutating func append(_ element: Element) {
    assert(
      !elements.contains(where: { $0.key == element.key }),
      "Definitions that share a key must be adjacent: \(element.key)")
    lastUsed = elements.count
    elements.append(element)
  }

  mutating func set(_ new: Any?, forKey key: InputKey, inputOrigin: InputOrigin)
  {
    guard let index = position(ofKey: key) else {
      append(Element(key: key, value: new, inputOrigin: inputOrigin))
      return
    }
    // Merge the source values. We need to keep track of any previous source
    // indexes we have used for this key.
    elements[index].value = new
    elements[index].inputOrigin.formUnion(inputOrigin)
    elements[index].shouldClearArrayIfParsed = true
  }

  /// Attributes the value of the given key to one more place in the input.
  mutating func addOrigin(_ inputOrigin: InputOrigin, forKey key: InputKey) {
    guard let index = position(ofKey: key) else { return }
    elements[index].inputOrigin.formUnion(inputOrigin)
  }

  mutating func element(forKey key: InputKey) -> Element? {
    position(ofKey: key).map { elements[$0] }
  }

  mutating func update<A>(
    forKey key: InputKey, inputOrigin: InputOrigin, initial: [A],
    closure: (inout [A]) -> Void
  ) {
    if position(ofKey: key) == nil {
      append(Element(key: key, value: nil, inputOrigin: InputOrigin()))
    }
    let index = lastUsed
    var value = (elements[index].value as? [A]) ?? initial
    // Leave `value` as the array's only owner, so that it grows in place.
    elements[index].value = nil
    // The first time a value is parsed from command line, empty array of any default values.
    if elements[index].shouldClearArrayIfParsed {
      value.removeAll()
      elements[index].shouldClearArrayIfParsed = false
    }
    closure(&value)
    elements[index].value = value
    elements[index].inputOrigin.formUnion(inputOrigin)
  }
}
