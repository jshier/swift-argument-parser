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

import Testing

@testable import ArgumentParser

/// Text that's all ASCII is handled as bytes.
///
/// A character that isn't sends the
/// same text the other way, which has to give the same result.
@Suite struct StringFastPathTests {
  /// Words, spaces, and line feeds in every arrangement that a small generator
  /// makes of them.
  static let texts: [String] = {
    let pieces = [
      "a", "word", "longerword", " ", "  ", "\n", "\n\n", "x\n", " y", "'",
      "\\",
    ]
    var state: UInt64 = 7
    return [
      "", " ", "\n", "\n\n", " \n ", "one", "a b", "trailing \n",
    ]
      + (0..<600).map { count in
        (0..<(count % 14)).map { _ in
          state =
            state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
          return pieces[Int((state >> 33) % UInt64(pieces.count))]
        }.joined()
      }
  }()

  /// Replaces a letter with one that isn't ASCII.
  private func slow(_ text: String) -> String {
    text.replacingOccurrences("a", "é")
  }

  @Test func wrapping() {
    for text in Self.texts where text.contains("a") {
      for (columns, indent) in [(5, 0), (8, 3), (12, 4), (80, 0)] {
        #expect(
          slow(text.wrapped(to: columns, wrappingIndent: indent))
            == slow(text).wrapped(to: columns, wrappingIndent: indent),
          "\(text.debugDescription) to \(columns), \(indent)")
      }
    }
  }

  @Test func wrappingToAnyWidth() {
    #expect("a b\nc d".wrapped(to: .max) == "a b\nc d")
    #expect("é b\nc d".wrapped(to: .max) == "é b\nc d")
  }

  @Test func replacing() {
    for text in Self.texts where text.contains("a") {
      for (old, new) in [("'", "'\\''"), ("\\", "\\\\"), ("wo", "")] {
        #expect(
          slow(text.replacing(old, with: new))
            == slow(text).replacing(old, with: new),
          "\(text.debugDescription), \(old)")
      }
    }
  }

  @Test func indenting() {
    for text in Self.texts {
      let expected = text.split(
        separator: "\n", omittingEmptySubsequences: false
      ).map { $0.isEmpty ? "" : "   " + $0 }.joined(separator: "\n")
      #expect(text.indentingEachLine(by: 3) == expected)
    }
    #expect("a\r\nb\nc".indentingEachLine(by: 1) == " a\r\nb\n c")
  }

  @Test func uniquing() {
    #expect(Array(0..<20).uniquing().count == 20)
    var next = 0
    let once = AnyIterator<Int> {
      next += 1
      return next < 20 ? next % 10 : nil
    }
    #expect(once.uniquing().count == 10)
    #expect([3, 1, 3, 2, 1].uniquing() == [3, 1, 2])
    #expect((Array(0..<9) + [3, 9, 0]).uniquing() == Array(0...9))
    #expect([Int]().uniquing() == [])
  }
}

extension String {
  fileprivate func replacingOccurrences(_ old: Character, _ new: Character)
    -> String
  {
    String(map { $0 == old ? new : $0 })
  }
}
