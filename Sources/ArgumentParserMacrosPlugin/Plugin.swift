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

#if Macros
import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct ArgumentParserMacrosPlugin: CompilerPlugin {
  let providingMacros: [any Macro.Type] = [DirectParsingMacro.self]
}
#else
// Without the `Macros` trait, this target is built but does nothing.
@main
struct ArgumentParserMacrosPlugin {
  static func main() {}
}
#endif
