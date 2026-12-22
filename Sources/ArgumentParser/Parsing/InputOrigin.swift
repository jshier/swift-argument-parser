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

/// Specifies where a given input came from.
///
/// When reading from the command line, a value might originate from a single
/// index, multiple indices, or from part of an index. For this command:
///
///     struct Example: ParsableCommand {
///         @Flag(name: .short) var verbose = false
///         @Flag(name: .short) var expert = false
///
///         @Option var count: Int
///     }
///
/// ...with this usage:
///
///     $ example -ve --count 5
///
/// The parsed value for the `count` property will come from indices `1` and
/// `2`, while the value for `verbose` will come from index `1`, sub-index `0`.
struct InputOrigin: Equatable, ExpressibleByArrayLiteral {
  enum Element: Comparable, Hashable {
    /// The input value came from a property's default value, not from a
    /// command line argument.
    case defaultValue

    /// The input value came from the specified index in the argument string.
    case argumentIndex(SplitArguments.Index)

    var baseIndex: Int? {
      switch self {
      case .defaultValue:
        return nil
      case .argumentIndex(let i):
        return i.inputIndex.rawValue
      }
    }

    var subIndex: Int? {
      switch self {
      case .defaultValue:
        return nil
      case .argumentIndex(let i):
        switch i.subIndex {
        case .complete: return nil
        case .sub(let n): return n
        }
      }
    }
  }

  /// The elements, unique and in ascending order.
  ///
  /// Nearly every origin has no elements or one, so those are stored without
  /// allocating. `many` always holds at least two, which makes equal origins
  /// have equal storage.
  private enum Storage: Equatable {
    case none
    case one(Element)
    case many([Element])
  }

  private var storage: Storage = .none

  var elements: [Element] {
    switch storage {
    case .none: return []
    case .one(let element): return [element]
    case .many(let elements): return elements
    }
  }

  var isEmpty: Bool {
    if case .none = storage { return true }
    return false
  }

  /// The only element, if there's exactly one.
  var soleElement: Element? {
    if case .one(let element) = storage { return element }
    return nil
  }

  var firstElement: Element {
    switch storage {
    case .none: fatalError("Invalid 'InputOrigin' with no positions")
    case .one(let element): return element
    case .many(let elements): return elements[0]
    }
  }

  init() {}

  init(elements: [Element]) {
    for element in elements { insert(element) }
  }

  init(element: Element) {
    storage = .one(element)
  }

  init(arrayLiteral elements: Element...) {
    self.init(elements: elements)
  }

  init(argumentIndex: SplitArguments.Index) {
    self.init(element: .argumentIndex(argumentIndex))
  }

  mutating func insert(_ other: Element) {
    switch storage {
    case .none:
      storage = .one(other)
    case .one(let element):
      if other == element { return }
      storage = .many(element < other ? [element, other] : [other, element])
    case .many(var elements):
      // Leave `elements` as the array's only owner while it changes.
      storage = .none
      elements.insertSorted(other)
      storage = .many(elements)
    }
  }

  func inserting(_ other: Element) -> Self {
    var result = self
    result.insert(other)
    return result
  }

  mutating func formUnion(_ other: InputOrigin) {
    switch other.storage {
    case .none:
      break
    case .one(let element):
      insert(element)
    case .many(let others):
      switch storage {
      case .none:
        storage = other.storage
      case .one(let element):
        storage = other.storage
        insert(element)
      case .many(var elements):
        storage = .none
        // Origins are nearly always joined in the order of the input.
        // swift-format-ignore: NeverForceUnwrap
        // `many` is never empty.
        if elements.last! < others[0] {
          elements.append(contentsOf: others)
        } else {
          elements = Self.merging(elements, others)
        }
        storage = .many(elements)
      }
    }
  }

  func forEach(_ closure: (Element) -> Void) {
    switch storage {
    case .none: break
    case .one(let element): closure(element)
    // swift-format-ignore: ReplaceForEachWithForLoop
    case .many(let elements): elements.forEach(closure)
    }
  }

  /// Returns the unique elements of two sorted arrays, sorted.
  private static func merging(
    _ left: [Element], _ right: [Element]
  ) -> [Element] {
    var result: [Element] = []
    result.reserveCapacity(left.count + right.count)
    var l = 0
    var r = 0
    while l < left.count, r < right.count {
      if left[l] < right[r] {
        result.append(left[l])
        l += 1
      } else {
        if left[l] == right[r] { l += 1 }
        result.append(right[r])
        r += 1
      }
    }
    result.append(contentsOf: left[l...])
    result.append(contentsOf: right[r...])
    return result
  }
}

extension Array where Element == InputOrigin.Element {
  /// Inserts the element at its place in this sorted array, unless it's
  /// already there.
  fileprivate mutating func insertSorted(_ element: Element) {
    var index = endIndex
    while index > startIndex, element < self[index - 1] { index -= 1 }
    if index > startIndex, self[index - 1] == element { return }
    insert(element, at: index)
  }
}

extension InputOrigin {
  var isDefaultValue: Bool {
    if case .one(.defaultValue) = storage { return true }
    return false
  }
}

extension InputOrigin.Element {
  static func < (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.argumentIndex(let l), .argumentIndex(let r)):
      return l < r
    case (.argumentIndex, .defaultValue):
      return true
    case (.defaultValue, _):
      return false
    }
  }
}
