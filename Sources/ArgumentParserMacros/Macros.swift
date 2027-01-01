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
/// The library does that only with the package's `DynamicParsing` trait.
/// Without it, which is the default, every command and option group needs the
/// macro, and a program is smaller and launches faster still: what reflects
/// and decodes isn't in it.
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
/// Nothing else about the type changes. With the `DynamicParsing` trait, types
/// with and without the macro can be used together, as commands, subcommands,
/// and option groups.
///
/// The type must be a structure, and if the `Codable` trait has it conform to
/// `Decodable`, use the synthesized `init(from:)`.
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
