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

import Testing

@testable import ArgumentParser

let shortSample = """
  Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Lectus proin nibh nisl condimentum id. Semper feugiat nibh sed pulvinar proin gravida hendrerit. Massa id neque aliquam vestibulum morbi blandit cursus risus at. Iaculis urna id volutpat lacus laoreet. Netus et malesuada fames ac turpis egestas sed tempus urna.
  """

let longSample = """
  Pretium vulputate sapien nec sagittis aliquam malesuada bibendum. Ut diam quam nulla porttitor.

  Egestas egestas fringilla phasellus faucibus. Amet dictum sit amet justo donec enim diam. Consectetur adipiscing elit duis tristique.

  Enim lobortis scelerisque fermentum dui.

  Et leo duis ut diam quam.

  Integer eget aliquet nibh praesent tristique magna sit. Faucibus turpis in eu mi bibendum neque egestas congue quisque.       Risus nec feugiat in fermentum posuere urna nec tincidunt.
  """

let jsonSample = """
  {
    "level1": {
      "level2": {
        "level3": true
      }
    }
  }
  """

// MARK: -

@Suite struct StringWrappingTests {
  @Test func short() {
    #expect(
      shortSample.wrapped(to: 40) == """
        Lorem ipsum dolor sit amet, consectetur
        adipiscing elit, sed do eiusmod tempor
        incididunt ut labore et dolore magna
        aliqua. Lectus proin nibh nisl
        condimentum id. Semper feugiat nibh sed
        pulvinar proin gravida hendrerit. Massa
        id neque aliquam vestibulum morbi
        blandit cursus risus at. Iaculis urna
        id volutpat lacus laoreet. Netus et
        malesuada fames ac turpis egestas sed
        tempus urna.
        """)

    #expect(
      shortSample.wrapped(to: 80) == """
        Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor
        incididunt ut labore et dolore magna aliqua. Lectus proin nibh nisl condimentum
        id. Semper feugiat nibh sed pulvinar proin gravida hendrerit. Massa id neque
        aliquam vestibulum morbi blandit cursus risus at. Iaculis urna id volutpat
        lacus laoreet. Netus et malesuada fames ac turpis egestas sed tempus urna.
        """)
  }

  @Test func shortWithIndent() {
    #expect(
      shortSample.wrapped(to: 60, wrappingIndent: 10) == """
                  Lorem ipsum dolor sit amet, consectetur
                  adipiscing elit, sed do eiusmod tempor incididunt
                  ut labore et dolore magna aliqua. Lectus proin
                  nibh nisl condimentum id. Semper feugiat nibh sed
                  pulvinar proin gravida hendrerit. Massa id neque
                  aliquam vestibulum morbi blandit cursus risus at.
                  Iaculis urna id volutpat lacus laoreet. Netus et
                  malesuada fames ac turpis egestas sed tempus urna.
        """)
  }

  @Test func long() {
    #expect(
      longSample.wrapped(to: 40) == """
        Pretium vulputate sapien nec sagittis
        aliquam malesuada bibendum. Ut diam
        quam nulla porttitor.

        Egestas egestas fringilla phasellus
        faucibus. Amet dictum sit amet justo
        donec enim diam. Consectetur adipiscing
        elit duis tristique.

        Enim lobortis scelerisque fermentum
        dui.

        Et leo duis ut diam quam.

        Integer eget aliquet nibh praesent
        tristique magna sit. Faucibus turpis in
        eu mi bibendum neque egestas congue
        quisque.       Risus nec feugiat in
        fermentum posuere urna nec tincidunt.
        """)

    #expect(
      longSample.wrapped(to: 80) == """
        Pretium vulputate sapien nec sagittis aliquam malesuada bibendum. Ut diam quam
        nulla porttitor.

        Egestas egestas fringilla phasellus faucibus. Amet dictum sit amet justo donec
        enim diam. Consectetur adipiscing elit duis tristique.

        Enim lobortis scelerisque fermentum dui.

        Et leo duis ut diam quam.

        Integer eget aliquet nibh praesent tristique magna sit. Faucibus turpis in eu
        mi bibendum neque egestas congue quisque.       Risus nec feugiat in fermentum
        posuere urna nec tincidunt.
        """)
  }

  @Test func longWithIndent() {
    #expect(
      longSample.wrapped(to: 60, wrappingIndent: 10) == """
                  Pretium vulputate sapien nec sagittis aliquam
                  malesuada bibendum. Ut diam quam nulla porttitor.

                  Egestas egestas fringilla phasellus faucibus.
                  Amet dictum sit amet justo donec enim diam.
                  Consectetur adipiscing elit duis tristique.

                  Enim lobortis scelerisque fermentum dui.

                  Et leo duis ut diam quam.

                  Integer eget aliquet nibh praesent tristique
                  magna sit. Faucibus turpis in eu mi bibendum
                  neque egestas congue quisque.       Risus nec
                  feugiat in fermentum posuere urna nec tincidunt.
        """)
  }

  @Test func json() {
    #expect(
      jsonSample.wrapped(to: 80) == """
        {
          "level1": {
            "level2": {
              "level3": true
            }
          }
        }
        """)
  }

  @Test func jsonWithIndent() {
    #expect(
      jsonSample.wrapped(to: 80, wrappingIndent: 10) == """
                  {
                    "level1": {
                      "level2": {
                        "level3": true
                      }
                    }
                  }
        """)
  }

  @Test func indent() {
    #expect(
      shortSample.wrapped(to: 40).indentingEachLine(by: 10)
        == shortSample.wrapped(to: 50, wrappingIndent: 10))
    #expect(
      longSample.wrapped(to: 40).indentingEachLine(by: 10)
        == longSample.wrapped(to: 50, wrappingIndent: 10))

    #expect("".indentingEachLine(by: 10) == "")
    #expect("\n".indentingEachLine(by: 10) == "\n")
    #expect("a\n".indentingEachLine(by: 10) == "          a\n")
    #expect("\na\n".indentingEachLine(by: 10) == "\n          a\n")
    #expect(
      "a\n\nb\n".indentingEachLine(by: 10)
        == "          a\n\n          b\n")
    #expect(
      "\na\n\nb\n".indentingEachLine(by: 10)
        == "\n          a\n\n          b\n")
  }

  @Test func hangingIndent() {
    #expect(
      shortSample.wrapped(to: 40).hangingIndentingEachLine(by: 10)
        == String(shortSample.wrapped(to: 50, wrappingIndent: 10).dropFirst(10))
    )
    #expect(
      longSample.wrapped(to: 40).hangingIndentingEachLine(by: 10)
        == String(longSample.wrapped(to: 50, wrappingIndent: 10).dropFirst(10)))

    #expect("".hangingIndentingEachLine(by: 10) == "")
    #expect("\n".hangingIndentingEachLine(by: 10) == "\n")
    #expect("a\n".hangingIndentingEachLine(by: 10) == "a\n")
    #expect("\na\n".hangingIndentingEachLine(by: 10) == "\n          a\n")
    #expect(
      "a\n\nb\n".hangingIndentingEachLine(by: 10)
        == "a\n\n          b\n")
    #expect(
      "\na\n\nb\n".hangingIndentingEachLine(by: 10)
        == "\n          a\n\n          b\n")
  }

  /// ASCII strings are wrapped by their bytes, which must give what wrapping
  /// by characters does.
  @Test(
    arguments: [
      "", "\n", "\n\n", " ", "a", "a\n", "\na", "a\n\nb", "  a  b  ",
      "one two three", "abcdefghijklmnop", "abcdefghij klm",
      "a abcdefghijklmnop b", "trailing \n spaces \n",
      shortSample, longSample, jsonSample,
    ])
  func asciiMatchesCharacters(sample: String) throws {
    for columns in [1, 2, 3, 5, 7, 10, 40, 80, 1000, .max] {
      for indent in [0, 1, 26] {
        let wrapped = try #require(
          sample.wrappedASCII(columns: columns, indent: indent))
        #expect(
          wrapped == sample.wrappedCharacters(columns: columns, indent: indent))
      }
    }
    let substring = "xx\(sample)yy".dropFirst(2).dropLast(2)
    #expect(
      substring.wrapped(to: 12, wrappingIndent: 2)
        == sample.wrapped(to: 12, wrappingIndent: 2))
  }

  @Test(arguments: ["é", "a\r\nb", "a \u{301}b", "日本 語"])
  func otherCharactersArentWrappedByBytes(sample: String) {
    #expect(sample.wrappedASCII(columns: 10, indent: 0) == nil)
    #expect(
      sample.wrapped(to: 2) == sample.wrappedCharacters(columns: 2, indent: 0))
  }

  @Test(
    arguments: [
      "", "\n", "\n\n", "a", "a\n", "\na", "a\n\nb", "é\n\n日本\u{301}\n\u{301}x",
      shortSample, longSample, jsonSample,
    ])
  func indentingBytesMatchesCharacters(sample: String) throws {
    for count in [0, 1, 8] {
      let indented = try #require(sample.indentingEachLineByBytes(by: count))
      #expect(indented == sample.indentingEachLineByCharacters(by: count))
    }
  }

  @Test func carriageReturnsArentIndentedByBytes() {
    let sample = "a\r\nb\nc"
    #expect(sample.indentingEachLineByBytes(by: 2) == nil)
    #expect(sample.indentingEachLine(by: 2) == "  a\r\nb\n  c")
  }

  /// Escaping replaces ASCII characters by their bytes where that gives what
  /// replacing characters does.
  @Test(arguments: ["'", "\\", ":", "[", "-", " "])
  func replacingBytesMatchesCharacters(old: String) {
    for sample in [
      "", old, old + old, "a\(old)", "\(old)a", "a\(old)b\(old)\(old)c",
      "é a\(old)b é", "a\r\n\(old)\r\nb", "no match", "naïve", longSample,
    ] {
      for new in ["", "x", "\\\(old)", "'\\''", "é"] {
        let expected = sample.replacingCharacters(old, with: new)
        #expect(sample.replacing(old, with: new) == expected)
        if sample.utf8.allSatisfy({ $0 < 0x80 }) {
          #expect(sample.replacingByte(old, with: new) == expected)
        }
      }
    }
  }

  @Test func replacingBesideOtherCharacters() {
    // The quotation mark is part of a longer character.
    let sample = "a'\u{301}b'c"
    #expect(sample.replacingByte("'", with: "x") == nil)
    #expect(sample.replacing("'", with: "x") == "a'\u{301}bxc")
    #expect("é'c".replacing("'", with: "x") == "éxc")
    // These are equal to characters outside ASCII.
    for old in [";", "`", "K"] {
      #expect(old.replacingByte(old, with: "x") == nil)
    }
    #expect("\u{37E}".replacing(";", with: "x") == "x")
    #expect("abab".replacing("ab", with: "c") == "cc")
  }
}
