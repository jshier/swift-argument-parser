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

public import ArgumentParser
import ArgumentParserMacros

// Made by Scripts/direct-commands. Change BenchmarkCommands instead.

// swift-format-ignore-file

public enum Direct {}
public protocol DirectTreeLeaf: ParsableCommand {}

// MARK: Two options

/// The smallest realistic command.
extension Direct {
  @DirectParsing
public struct Tiny: ParsableCommand {
  @Option public var name = "x"
  @Flag public var loud = false

  public init() {}

  public static let arguments = ["--name", "y", "--loud"]
}
}

// MARK: Thirty options

extension Direct {
public enum ReadMode: String, ExpressibleByArgument, CaseIterable, Sendable {
  case read, map
}
}

extension Direct {
public enum Codec: String, ExpressibleByArgument, CaseIterable, Sendable {
  case archived, none, lzbitmap, lzfse, zlib, lzvn
}
}

/// A single command with many options, most of them with help.
extension Direct {
  @DirectParsing
public struct Wide: ParsableCommand {
  public static let configuration = CommandConfiguration(
    commandName: "wide",
    abstract: "Expand, list, and verify archives of many formats.",
    discussion: """
      Without -d, each archive is expanded beside itself: one top-level item \
      moved out, several in a folder named after the archive. With -d, into \
      that directory, failing on items already there unless --overwrite.

      Exit status: 0 success, 1 a failure, 64 a usage error.
      """)

  @Argument(help: "The archives.")
  public var archives: [String]
  @Option(
    name: [.customShort("d"), .long],
    help: "Extract into this directory instead of beside the archive.")
  public var directory: String?
  @Flag(name: [.customShort("l"), .long], help: "List the entries.")
  public var list = false
  @Flag(name: [.customShort("t"), .long], help: "Verify; write nothing.")
  public var test = false
  @Flag(help: "Check the signature without decoding.")
  public var authenticate = false
  @Flag(help: "Print the archive's header only.")
  public var info = false
  @Flag(name: .shortAndLong, help: "Print what was extracted, with timings.")
  public var verbose = false
  @Flag(help: "Show the extraction's progress on standard error.")
  public var progress = false
  @Flag(help: "Replace existing items.")
  public var overwrite = false
  @Flag(help: "Don't copy the archive's quarantine attribute.")
  public var noQuarantine = false
  @Option(help: "The password. Omit it to be asked.")
  public var password: String?
  @Option(help: "A file holding the password.")
  public var passwordFile: String?
  @Option(help: "The symmetric key, hex or base64.")
  public var key: String?
  @Option(help: "A file holding the symmetric key's bytes.")
  public var keyFile: String?
  @Option(help: "The recipient's P-256 private key, PEM.")
  public var recipientKeyFile: String?
  @Option(help: "A P-256 public key to verify the signature with.")
  public var signerKeyFile: String?
  @Flag(help: "Use the certificate chain without evaluating its trust.")
  public var untrustedChain = false
  @Option(help: "The PEM private key that opens the archive's key.")
  public var authenticationKey: String?
  @Flag(help: "Download that private key from the archive's URL.")
  public var fetchKey = false
  @Option(name: .shortAndLong, help: "Write the contents to this file.")
  public var output: String?
  @Option(help: "With --output: the first byte of the contents to write.")
  public var rangeOffset: Int?
  @Option(help: "With --output: how many bytes to write.")
  public var rangeSize: Int?
  @Flag(help: "Skip checking checksums.")
  public var noVerify = false
  @Option(help: "Segments decoded at once.")
  public var decodeThreads: Int?
  @Option(help: "Writers in file system calls at once.")
  public var fileSystemWidth = 5
  @Option(help: "Threads in the passes after the writers.")
  public var passWidth = 6
  @Option(help: "Writers compressing and writing files.")
  public var writerThreads = 24
  @Option(help: "Decoded segments held beyond one per decoder.")
  public var extraBuffers: Int?
  @Option(help: "How segments are read.")
  public var input = ReadMode.read
  @Option(
    help: ArgumentHelp(
      "How files are stored.",
      discussion: """
        archived (the default): compressed as the archive asks. none: \
        uncompressed, the fastest. Or every file compressed where it saves \
        space, from the fastest to the smallest: lzbitmap, lzfse, zlib.
        """))
  public var diskCompression = Codec.archived

  public init() {}

  public func validate() throws {
    guard !archives.isEmpty else {
      throw ValidationError("No archive given.")
    }
  }

  public static let oneArgument = ["a.zip"]
  public static let arguments = [
    "a.zip", "-d", "out", "--decode-threads", "8", "-v",
    "--disk-compression", "none",
  ]
  public static let unknownOption = ["a.zip", "--nope"]
}
}

// MARK: Subcommands and option groups

extension Direct {
public enum LogLevel: String, EnumerableFlag, Sendable {
  case quiet, normal, debug
}
}

extension Direct {
  @DirectParsing
public struct LocationOptions: ParsableArguments {
  @Option(help: "The package's directory.") public var packagePath: String?
  @Option(help: "The build's directory.") public var scratchPath: String?
  @Option(help: "The shared cache's directory.") public var cachePath: String?
  @Option(help: "The configuration's directory.")
  public var configPath: String?

  public init() {}
}
}

extension Direct {
  @DirectParsing
public struct LoggingOptions: ParsableArguments {
  @Flag(help: "How much to print.") public var level = LogLevel.normal
  @Flag(inversion: .prefixedNo, help: "Color the output.")
  public var color = true
  @Flag(name: .shortAndLong, help: "Print more. Repeat for more still.")
  public var verbose: Int

  public init() {}
}
}

extension Direct {
  @DirectParsing
public struct BuildOptions: ParsableArguments {
  @Option(name: .shortAndLong, help: "The configuration to build.")
  public var configuration = "debug"
  @Option(name: .shortAndLong, help: "Jobs run at once.")
  public var jobs: Int?
  @Option(help: "Flags for the compiler.") public var swiftc: [String] = []
  @Option(help: "Flags for the linker.") public var linker: [String] = []
  @Flag(help: "Build the tests too.") public var buildTests = false
  @Option(help: "How sources are read.") public var reading = ReadMode.map

  public init() {}
}
}


/// Declares a subcommand with three option groups and arguments.
extension Direct {
  @DirectParsing
public struct Build: DirectTreeLeaf {
  public static let configuration = CommandConfiguration(
    abstract: "Build the package.", aliases: ["b"])
  @OptionGroup public var location: LocationOptions
  @OptionGroup public var logging: LoggingOptions
  @OptionGroup(title: "Build Options") public var build: BuildOptions
  @Option(help: "The product to build.") public var product: String?
  @Argument(help: "The targets to build.") public var targets: [String] = []
  public init() {}
}
}

extension Direct {
  @DirectParsing
public struct Test: DirectTreeLeaf {
  public static let configuration = CommandConfiguration(
    abstract: "Test the package.")
  @OptionGroup public var location: LocationOptions
  @OptionGroup public var logging: LoggingOptions
  @OptionGroup(title: "Build Options") public var build: BuildOptions
  @Option(help: "Which tests to run.") public var filter: [String] = []
  @Flag(help: "Run tests in parallel.") public var parallel = false
  public init() {}
}
}

extension Direct {
  @DirectParsing
public struct Run: DirectTreeLeaf {
  public static let configuration = CommandConfiguration(
    abstract: "Run a product.")
  @OptionGroup public var location: LocationOptions
  @OptionGroup public var logging: LoggingOptions
  @OptionGroup(title: "Build Options") public var build: BuildOptions
  @Argument(help: "The product to run.") public var product: String?
  @Argument(parsing: .captureForPassthrough, help: "The arguments for it.")
  public var arguments: [String] = []
  public init() {}
}
}

extension Direct {
  @DirectParsing
public struct Clean: DirectTreeLeaf {
  public static let configuration = CommandConfiguration(
    abstract: "Delete what was built.")
  @OptionGroup public var location: LocationOptions
  @OptionGroup public var logging: LoggingOptions
  public init() {}
}
}

extension Direct {
  @DirectParsing
public struct Resolve: DirectTreeLeaf {
  public static let configuration = CommandConfiguration(
    abstract: "Resolve the dependencies.")
  @OptionGroup public var location: LocationOptions
  @OptionGroup public var logging: LoggingOptions
  @Argument(help: "The dependency to resolve.") public var name: String?
  @Option(help: "The version to use.") public var version: String?
  public init() {}
}
}

extension Direct {
  @DirectParsing
public struct Update: DirectTreeLeaf {
  public static let configuration = CommandConfiguration(
    abstract: "Update the dependencies.")
  @OptionGroup public var location: LocationOptions
  @OptionGroup public var logging: LoggingOptions
  @Flag(name: [.long, .customShort("n")], help: "Only show what would change.")
  public var dryRun = false
  @Argument(help: "The dependencies to update.") public var names: [String] = []
  public init() {}
}
}

extension Direct {
  @DirectParsing
public struct Package: ParsableCommand {
  public static let configuration = CommandConfiguration(
    abstract: "Change or inspect the package.",
    subcommands: [Clean.self, Resolve.self, Update.self])
  public init() {}
}
}

/// A tree of subcommands that share option groups, like a build tool's.
extension Direct {
  @DirectParsing
public struct Tree: ParsableCommand {
  public static let configuration = CommandConfiguration(
    commandName: "tree",
    abstract: "Build, test, and run packages.",
    version: "1.2.3",
    subcommands: [Build.self, Test.self, Run.self, Package.self],
    defaultSubcommand: Build.self)
  public init() {}

  public static let arguments = [
    "test", "-c", "release", "--jobs", "8", "-vv", "--filter", "One",
    "--filter", "Two", "--no-color",
  ]
  public static let nestedArguments = [
    "package", "update", "--dry-run", "--package-path", "/tmp/p", "one", "two",
  ]
  public static let passthroughArguments = [
    "run", "-c", "release", "tool", "--flag", "--name", "value", "file",
  ]
}
}

// MARK: Many inputs

/// A command given many inputs, as a shell's wildcard does.
extension Direct {
  @DirectParsing
public struct Files: ParsableCommand {
  @Flag(name: .shortAndLong) public var recursive = false
  @Option(name: .shortAndLong) public var define: [String] = []
  @Argument public var files: [String] = []

  public init() {}

  public static func fileArguments(_ count: Int) -> [String] {
    ["-r"] + (0..<count).map { "Sources/Module/File\($0).swift" }
  }

  public static func optionArguments(_ count: Int) -> [String] {
    (0..<count).flatMap { ["--define", "KEY\($0)"] }
  }
}
}
