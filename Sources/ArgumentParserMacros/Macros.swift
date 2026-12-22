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
/// Makes parsing a type quicker by generating the code that finds and sets its
/// properties.
///
/// Without this macro, `ArgumentParser` finds a type's options, arguments, and
/// flags by reflecting an instance of it, and sets them by decoding another.
/// Most of the time that parsing takes goes to those two, above all in a
/// program that parses its arguments once, when it launches.
///
/// Attach the macro to each command and option group:
///
/// ```swift
/// import ArgumentParser
/// import ArgumentParserMacros
///
/// @DirectParsing
/// struct Repeat: ParsableCommand {
///   @Option var count = 2
///   @Argument var phrase: String
/// }
/// ```
///
/// Nothing else about the type changes. Types with and without the macro can
/// be used together, as commands, subcommands, and option groups.
///
/// The type must be a structure and use the synthesized `init(from:)`.
/// Properties that aren't parsed keep the values that `init()` gives them.
@attached(
  extension,
  names: named(_handsOverProperties), named(_describeProperties),
  named(_decodeProperties)
)
public macro DirectParsing() =
  #externalMacro(
    module: "ArgumentParserMacrosPlugin", type: "DirectParsingMacro")
#endif
