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

extension StringProtocol where SubSequence == Substring {
  func wrapped(to columns: Int, wrappingIndent: Int = 0) -> String {
    let columns = columns - wrappingIndent
    guard columns > 0 else {
      // Skip wrapping logic if the number of columns is less than 1 in release
      // builds and assert in debug builds.
      assertionFailure(
        "`columns - wrappingIndent` should be always be greater than 0.")
      return ""
    }

    return wrappedASCII(columns: columns, indent: wrappingIndent)
      ?? wrappedCharacters(columns: columns, indent: wrappingIndent)
  }

  /// Wraps a string of any characters, for `wrapped(to:wrappingIndent:)`.
  func wrappedCharacters(columns: Int, indent wrappingIndent: Int) -> String {
    var result: [Substring] = []

    var currentIndex = startIndex

    while true {
      let nextChunk = self[currentIndex...].prefix(columns)
      if let lastLineBreak = nextChunk.lastIndex(of: "\n") {
        result.append(
          contentsOf: self[currentIndex..<lastLineBreak].split(
            separator: "\n", omittingEmptySubsequences: false))
        currentIndex = index(after: lastLineBreak)
      } else if nextChunk.endIndex == self.endIndex {
        result.append(self[currentIndex...])
        break
      } else if let lastSpace = nextChunk.lastIndex(of: " ") {
        result.append(self[currentIndex..<lastSpace])
        currentIndex = index(after: lastSpace)
      } else if let nextSpace = self[currentIndex...].firstIndex(of: " ") {
        result.append(self[currentIndex..<nextSpace])
        currentIndex = index(after: nextSpace)
      } else {
        result.append(self[currentIndex...])
        break
      }
    }

    return
      result
      .map {
        $0.isEmpty ? $0 : String(repeating: " ", count: wrappingIndent) + $0
      }
      .joined(separator: "\n")
  }

  /// Wraps a string of ASCII characters, or returns `nil` if this one has any
  /// others.
  ///
  /// Every ASCII character is a byte, except for a carriage return with a line
  /// feed, so this follows the same steps without finding where characters
  /// end.
  func wrappedASCII(columns: Int, indent: Int) -> String? {
    let wrapped = utf8.withContiguousStorageIfAvailable { bytes -> [UInt8]? in
      guard
        bytes.allSatisfy({ $0 < 0x80 }), !bytes.contains(UInt8(ascii: "\r"))
      else { return nil }

      let newline = UInt8(ascii: "\n")
      let space = UInt8(ascii: " ")
      var result: [UInt8] = []
      // Room for every line to be about two thirds full.
      let fullLines = bytes.count / columns
      result.reserveCapacity(
        bytes.count + (fullLines + fullLines / 2 + 2) * (indent + 1))

      var isFirstLine = true
      func append(_ line: Range<Int>) {
        if !isFirstLine { result.append(newline) }
        isFirstLine = false
        guard !line.isEmpty else { return }
        result.append(contentsOf: repeatElement(space, count: indent))
        result.append(contentsOf: bytes[line])
      }

      var start = 0
      while true {
        let end = start + Swift.min(columns, bytes.count - start)
        let chunk = bytes[start..<end]
        if let lastLineBreak = chunk.lastIndex(of: newline) {
          var lineStart = start
          for index in start...lastLineBreak where bytes[index] == newline {
            append(lineStart..<index)
            lineStart = index + 1
          }
          start = lastLineBreak + 1
        } else if end == bytes.count {
          append(start..<end)
          return result
        } else if let nextSpace = chunk.lastIndex(of: space)
          ?? bytes[end...].firstIndex(of: space)
        {
          append(start..<nextSpace)
          start = nextSpace + 1
        } else {
          append(start..<bytes.count)
          return result
        }
      }
    }
    guard let bytes = wrapped ?? nil else { return nil }
    return String(decoding: bytes, as: UTF8.self)
  }

  /// Returns this string prefixed using a camel-case style.
  ///
  /// Example:
  ///
  ///     "hello".addingIntercappedPrefix("my")
  ///     // myHello
  func addingIntercappedPrefix(_ prefix: String) -> String {
    guard let firstChar = first else { return prefix }
    return "\(prefix)\(firstChar.uppercased())\(self.dropFirst())"
  }

  /// Returns this string prefixed using kebab-, snake-, or camel-case style
  /// depending on what can be detected from the string.
  ///
  /// Examples:
  ///
  ///     "hello".addingPrefixWithAutodetectedStyle("my")
  ///     // my-hello
  ///     "hello_there".addingPrefixWithAutodetectedStyle("my")
  ///     // my_hello_there
  ///     "hello-there".addingPrefixWithAutodetectedStyle("my")
  ///     // my-hello-there
  ///     "helloThere".addingPrefixWithAutodetectedStyle("my")
  ///     // myHelloThere
  func addingPrefixWithAutodetectedStyle(_ prefix: String) -> String {
    if contains("-") {
      return "\(prefix)-\(self)"
    } else if contains("_") {
      return "\(prefix)_\(self)"
    } else if first?.isLowercase == true && contains(where: { $0.isUppercase })
    {
      return addingIntercappedPrefix(prefix)
    } else {
      return "\(prefix)-\(self)"
    }
  }

  /// Returns a new string with the camel-case-based words of this string
  /// split by the specified separator.
  ///
  /// Examples:
  ///
  ///     "myProperty".convertedToSnakeCase()
  ///     // my_property
  ///     "myURLProperty".convertedToSnakeCase()
  ///     // my_url_property
  ///     "myURLProperty".convertedToSnakeCase(separator: "-")
  ///     // my-url-property
  func convertedToSnakeCase(separator: Character = "_") -> String {
    guard !isEmpty else { return "" }
    if let separator = separator.asciiValue,
      let result = asciiConvertedToSnakeCase(separator: separator)
    {
      return result
    }
    var result = ""
    // Whether we should append a separator when we see a uppercase character.
    var separateOnUppercase = true
    for index in indices {
      let nextIndex = self.index(after: index)
      let character = self[index]
      if character.isUppercase {
        if separateOnUppercase && !result.isEmpty {
          // Append the separator.
          result += "\(separator)"
        }
        // If the next character is uppercase and the next-next character is lowercase, like "L" in "URLSession", we should separate words.
        separateOnUppercase =
          nextIndex < endIndex && self[nextIndex].isUppercase
          && self.index(after: nextIndex) < endIndex
          && self[self.index(after: nextIndex)].isLowercase
      } else {
        // If the character is `separator`, we do not want to append another separator when we see the next uppercase character.
        separateOnUppercase = character != separator
      }
      // Append the lowercased character.
      result += character.lowercased()
    }
    return result
  }

  /// Returns this string converted to snake case, if it's all ASCII and its
  /// bytes are contiguous.
  ///
  /// The result matches `convertedToSnakeCase(separator:)`'s; it's `nil`
  /// otherwise. Property names are nearly always ASCII, and reading their bytes
  /// in place avoids both copies and the Unicode property lookups that
  /// `Character.isUppercase` and `Character.lowercased()` perform.
  private func asciiConvertedToSnakeCase(separator: UInt8) -> String? {
    let result = utf8.withContiguousStorageIfAvailable { input -> String? in
      // One pass finds any non-ASCII byte and counts the uppercase letters,
      // without branches, so that it vectorizes.
      var allBits: UInt8 = 0
      var uppercaseCount = 0
      var index = 0
      while index < input.count {
        let byte = input[index]
        allBits |= byte
        uppercaseCount &+= isASCIIUppercase(byte) ? 1 : 0
        index &+= 1
      }
      guard allBits < 0x80 else { return nil }
      // Without an uppercase letter, the string is already in snake case.
      guard uppercaseCount > 0 else { return String(self) }

      // A separator only goes before an uppercase letter, so this is enough
      // room, and a result of up to 15 bytes is stored without an allocation.
      let capacity = input.count + uppercaseCount
      if #available(macOS 11, iOS 14, tvOS 14, watchOS 7, *) {
        return String(unsafeUninitializedCapacity: capacity) { output in
          writeSnakeCase(input, separator: separator, into: output)
        }
      } else {
        let output = [UInt8](unsafeUninitializedCapacity: capacity) {
          output, count in
          count = writeSnakeCase(input, separator: separator, into: output)
        }
        return String(decoding: output, as: UTF8.self)
      }
    }
    return result ?? nil
  }

  /// Returns the edit distance between this string and the provided target string.
  ///
  /// Uses the Levenshtein distance algorithm internally.
  ///
  /// See: https://en.wikipedia.org/wiki/Levenshtein_distance
  ///
  /// Examples:
  ///
  ///     "kitten".editDistance(to: "sitting")
  ///     // 3
  ///     "bar".editDistance(to: "baz")
  ///     // 1
  func editDistance(to target: String) -> Int {
    let rows = self.count
    let columns = target.count

    if rows <= 0 || columns <= 0 {
      return Swift.max(rows, columns)
    }

    // Trim common prefix and suffix
    var selfStartTrim = self.startIndex
    var targetStartTrim = target.startIndex
    while selfStartTrim < self.endIndex && targetStartTrim < target.endIndex
      && self[selfStartTrim] == target[targetStartTrim]
    {
      self.formIndex(after: &selfStartTrim)
      target.formIndex(after: &targetStartTrim)
    }

    var selfEndTrim = self.endIndex
    var targetEndTrim = target.endIndex

    while selfEndTrim > selfStartTrim && targetEndTrim > targetStartTrim {
      let selfIdx = self.index(before: selfEndTrim)
      let targetIdx = target.index(before: targetEndTrim)

      guard self[selfIdx] == target[targetIdx] else {
        break
      }

      selfEndTrim = selfIdx
      targetEndTrim = targetIdx
    }

    // Equal strings
    guard
      !(selfStartTrim == self.endIndex && targetStartTrim == target.endIndex)
    else {
      return 0
    }

    // After trimming common prefix and suffix, self is empty.
    guard selfStartTrim < selfEndTrim else {
      return target.distance(
        from: targetStartTrim,
        to: targetEndTrim)
    }

    // After trimming common prefix and suffix, target is empty.
    guard targetStartTrim < targetEndTrim else {
      return distance(
        from: selfStartTrim,
        to: selfEndTrim)
    }

    let newSelf = self[selfStartTrim..<selfEndTrim]
    let newTarget = target[targetStartTrim..<targetEndTrim]

    let m = newSelf.count
    let n = newTarget.count

    // Initialize the levenshtein matrix with only two rows
    // current and previous.
    var previousRow = [Int](repeating: 0, count: n + 1)
    var currentRow = [Int](0...n)

    var sourceIdx = newSelf.startIndex
    for i in 1...m {
      swap(&previousRow, &currentRow)
      currentRow[0] = i

      var targetIdx = newTarget.startIndex
      for j in 1...n {
        // If characteres are equal for the levenshtein algorithm the
        // minimum will always be the substitution cost, so we can fast
        // path here in order to avoid min calls.
        if newSelf[sourceIdx] == newTarget[targetIdx] {
          currentRow[j] = previousRow[j - 1]
        } else {
          let deletion = previousRow[j]
          let insertion = currentRow[j - 1]
          let substitution = previousRow[j - 1]
          currentRow[j] =
            Swift.min(deletion, Swift.min(insertion, substitution)) + 1
        }
        // j += 1
        newTarget.formIndex(after: &targetIdx)
      }
      // i += 1
      newSelf.formIndex(after: &sourceIdx)
    }
    return currentRow[n]
  }

  func indentingEachLine(by n: Int) -> String {
    indentingEachLineByBytes(by: n) ?? indentingEachLineByCharacters(by: n)
  }

  /// Indents the lines of a string without carriage returns, or returns `nil`
  /// for one with any.
  ///
  /// Nothing else joins a line feed to make a longer character.
  func indentingEachLineByBytes(by n: Int) -> String? {
    let newline = UInt8(ascii: "\n")
    let indented = utf8.withContiguousStorageIfAvailable { bytes -> [UInt8]? in
      var lineBreaks = 0
      var hasCarriageReturn = false
      for byte in bytes {
        lineBreaks += byte == newline ? 1 : 0
        hasCarriageReturn = hasCarriageReturn || byte == UInt8(ascii: "\r")
      }
      guard !hasCarriageReturn else { return nil }

      let spacer = repeatElement(UInt8(ascii: " "), count: n)
      var result: [UInt8] = []
      result.reserveCapacity(bytes.count + (lineBreaks + 1) * n)
      var start = 0
      while true {
        let end = bytes[start...].firstIndex(of: newline) ?? bytes.count
        if start != end {
          result.append(contentsOf: spacer)
          result.append(contentsOf: bytes[start..<end])
        }
        guard end != bytes.count else { return result }
        result.append(newline)
        start = end + 1
      }
    }
    guard let bytes = indented ?? nil else { return nil }
    return String(decoding: bytes, as: UTF8.self)
  }

  /// Indents the lines of any string, for `indentingEachLine(by:)`.
  func indentingEachLineByCharacters(by n: Int) -> String {
    let lines = self.split(separator: "\n", omittingEmptySubsequences: false)
    let spacer = String(repeating: " ", count: n)
    return lines.map {
      $0.isEmpty ? $0 : spacer + $0
    }.joined(separator: "\n")
  }

  func hangingIndentingEachLine(by n: Int) -> String {
    let lines = self.split(
      separator: "\n",
      maxSplits: 1,
      omittingEmptySubsequences: false)
    guard lines.count == 2 else { return lines.joined(separator: "") }
    return "\(lines[0])\n\(lines[1].indentingEachLine(by: n))"
  }

  var nonEmpty: Self? {
    isEmpty ? nil : self
  }
}

extension Character {
  /// Returns a Boolean value indicating whether this character is valid for the
  /// command-line name of an option or flag.
  ///
  /// Only ASCII letters, numbers, dashes, and the underscore are valid name
  /// characters.
  var isValidForName: Bool {
    guard isASCII, let firstScalar = unicodeScalars.first else { return false }
    switch firstScalar.value {
    case 0x41...0x5A,  // uppercase
      0x61...0x7A,  // lowercase
      0x30...0x39,  // numbers
      0x5F,  // underscore
      0x2D:  // dash
      return true
    default:
      return false
    }
  }
}

private func isASCIIUppercase(_ byte: UInt8) -> Bool {
  byte &- UInt8(ascii: "A") < 26
}

private func isASCIILowercase(_ byte: UInt8) -> Bool {
  byte &- UInt8(ascii: "a") < 26
}

/// Writes `input`, an ASCII string, converted to snake case into `output`, and
/// returns the number of bytes written.
///
/// `output` must have room for `input.count` bytes plus one for each uppercase
/// letter in `input`.
private func writeSnakeCase(
  _ input: UnsafeBufferPointer<UInt8>, separator: UInt8,
  into output: UnsafeMutableBufferPointer<UInt8>
) -> Int {
  var count = 0
  // Whether we should append a separator when we see a uppercase character.
  var separateOnUppercase = true
  var index = 0
  while index < input.count {
    let byte = input[index]
    if isASCIIUppercase(byte) {
      if separateOnUppercase && count > 0 {
        output[count] = separator
        count += 1
      }
      // Separate words before an uppercase character that is followed by
      // another uppercase character and then a lowercase one, like "L" in
      // "URLSession".
      separateOnUppercase =
        index + 2 < input.count && isASCIIUppercase(input[index + 1])
        && isASCIILowercase(input[index + 2])
      // Append the lowercased character.
      output[count] = byte | 0x20
    } else {
      // If the character is `separator`, we do not want to append another
      // separator when we see the next uppercase character.
      separateOnUppercase = byte != separator
      output[count] = byte
    }
    count += 1
    index += 1
  }
  return count
}
