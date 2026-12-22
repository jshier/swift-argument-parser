//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Argument Parser open source project
//
// Copyright (c) 2021-2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//

import Testing

@testable import ArgumentParser

@Suite struct InputOriginTests {}

extension InputOriginTests {

  struct IsDefaultTestData: CustomTestStringConvertible {
    let id: String
    let elements: [InputOrigin.Element]
    let expectedIsDefaultValue: Bool
    var testDescription: String { id }
  }
  @Test(
    arguments: [
      IsDefaultTestData(
        id: "empty elements",
        elements: [],
        expectedIsDefaultValue: false),
      IsDefaultTestData(
        id: "single default value",
        elements: [
          .defaultValue
        ],
        expectedIsDefaultValue: true),
      IsDefaultTestData(
        id: "single argument index",
        elements: [
          .argumentIndex(SplitArguments.Index(inputIndex: 1))
        ],
        expectedIsDefaultValue: false
      ),
      IsDefaultTestData(
        id: "default value with argument index",
        elements: [
          .defaultValue,
          .argumentIndex(SplitArguments.Index(inputIndex: 1)),
        ],
        expectedIsDefaultValue: false
      ),
    ]
  )
  func isDefaultValue(tcData: IsDefaultTestData) {
    let inputOrigin = InputOrigin(elements: tcData.elements)
    #expect(inputOrigin.isDefaultValue == tcData.expectedIsDefaultValue)
  }

  private static func element(
    _ input: Int, _ sub: Int? = nil
  ) -> InputOrigin.Element {
    .argumentIndex(
      SplitArguments.Index(
        inputIndex: SplitArguments.InputIndex(rawValue: input),
        subIndex: sub.map { .sub($0) } ?? .complete))
  }

  /// Every way of adding elements gives the unique ones in order, however
  /// they're split between two origins.
  @Test func elementsAreUniqueAndSorted() {
    let elements: [InputOrigin.Element] = [
      Self.element(3), Self.element(1, 1), Self.element(1), .defaultValue,
      Self.element(3), Self.element(1, 0), Self.element(2),
    ]
    let sorted = [
      Self.element(1), Self.element(1, 0), Self.element(1, 1),
      Self.element(2), Self.element(3), .defaultValue,
    ]
    #expect(InputOrigin(elements: elements).elements == sorted)

    for split in 0...elements.count {
      let first = InputOrigin(elements: Array(elements[..<split]))
      let second = InputOrigin(elements: Array(elements[split...]))
      var union = first
      union.formUnion(second)
      #expect(union == InputOrigin(elements: elements))
      #expect(union.elements == sorted)

      var reversed = second
      reversed.formUnion(first)
      #expect(reversed == union)
    }
  }

  @Test func emptyAndSingleElements() {
    let empty = InputOrigin()
    #expect(empty.isEmpty)
    #expect(empty.elements == [])
    #expect(empty.soleElement == nil)

    let one = empty.inserting(Self.element(4))
    #expect(!one.isEmpty)
    #expect(one.soleElement == Self.element(4))
    #expect(one.firstElement == Self.element(4))
    #expect(one.inserting(Self.element(4)) == one)

    let two = one.inserting(Self.element(2))
    #expect(two.soleElement == nil)
    #expect(two.firstElement == Self.element(2))
    var visited: [InputOrigin.Element] = []
    // swift-format-ignore: ReplaceForEachWithForLoop
    two.forEach { visited.append($0) }
    #expect(visited == [Self.element(2), Self.element(4)])
  }
}
