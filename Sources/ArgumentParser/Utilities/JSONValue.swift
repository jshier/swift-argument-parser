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

/// A JSON value, written as Foundation's `JSONEncoder` does with the
/// `.prettyPrinted` and `.sortedKeys` output formatting options.
enum JSONValue {
  case string(String)
  case number(Int)
  case bool(Bool)
  case array([JSONValue])
  /// The members that are `nil` are left out.
  case object([String: JSONValue?])

  static func strings(_ strings: [String]) -> JSONValue {
    .array(strings.map(JSONValue.string))
  }

  func rendered() -> String {
    var output = ""
    write(to: &output, indentation: "")
    return output
  }

  private func write(to output: inout String, indentation: String) {
    let innerIndentation = indentation + "  "
    switch self {
    case .string(let string):
      output += string.jsonQuoted
    case .number(let number):
      output += "\(number)"
    case .bool(let bool):
      output += "\(bool)"
    case .array(let elements):
      output += "[\n"
      for (index, element) in elements.enumerated() {
        output += (index == 0 ? "" : ",\n") + innerIndentation
        element.write(to: &output, indentation: innerIndentation)
      }
      output += "\n" + indentation + "]"
    case .object(let members):
      let members = members.compactMapValues { $0 }.sorted {
        $0.key.utf8.lexicographicallyPrecedes($1.key.utf8)
      }
      output += "{\n"
      for (index, member) in members.enumerated() {
        output += (index == 0 ? "" : ",\n") + innerIndentation
        output += member.key.jsonQuoted + " : "
        member.value.write(to: &output, indentation: innerIndentation)
      }
      output += "\n" + indentation + "}"
    }
  }
}

extension String {
  /// This string as a JSON string literal.
  fileprivate var jsonQuoted: String {
    var result = "\""
    for scalar in unicodeScalars {
      switch scalar {
      case "\"": result += "\\\""
      case "\\": result += "\\\\"
      case "/": result += "\\/"
      case "\u{8}": result += "\\b"
      case "\u{C}": result += "\\f"
      case "\n": result += "\\n"
      case "\r": result += "\\r"
      case "\t": result += "\\t"
      case "\0"..<" ":
        let digits = String(scalar.value, radix: 16)
        result += "\\u" + String(repeating: "0", count: 4 - digits.count)
        result += digits
      default: result.unicodeScalars.append(scalar)
      }
    }
    return result + "\""
  }
}
