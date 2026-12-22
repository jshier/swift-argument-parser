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

import ArgumentParser
import BenchmarkCommands
import DirectBenchmarkCommands

#if canImport(Darwin)
import Darwin

/// The instructions this process has retired and the time, from the kernel's
/// own counters.
func counters() -> (instructions: UInt64, nanoseconds: UInt64) {
  var info = rusage_info_v4()
  _ = withUnsafeMutablePointer(to: &info) { pointer in
    pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
      proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0)
    }
  }
  return (info.ri_instructions, clock_gettime_nsec_np(CLOCK_UPTIME_RAW))
}

@inline(never)
func consume<T>(_ value: T) { withExtendedLifetime(value) {} }

func error(_ command: any ParsableCommand.Type, _ arguments: [String]) {
  do {
    consume(try command.parseAsRoot(arguments))
  } catch {
    consume(command.fullMessage(for: error, columns: 80))
  }
}

let cases: [(name: String, run: () throws -> Void)] = [
  ("tiny", { consume(try Tiny.parseAsRoot(Tiny.arguments)) }),
  ("wide", { consume(try Wide.parseAsRoot(Wide.arguments)) }),
  ("tree", { consume(try Tree.parseAsRoot(Tree.arguments)) }),
  ("tree-nested", { consume(try Tree.parseAsRoot(Tree.nestedArguments)) }),
  ("wide-help", { consume(Wide.helpMessage(columns: 80)) }),
  ("wide-error", { error(Wide.self, Wide.unknownOption) }),
  ("tree-zsh", { consume(Tree.completionScript(for: .zsh)) }),
  ("tree-bash", { consume(Tree.completionScript(for: .bash)) }),
  ("tree-fish", { consume(Tree.completionScript(for: .fish)) }),
  ("direct-tiny", { consume(try Direct.Tiny.parseAsRoot(Tiny.arguments)) }),
  ("direct-wide", { consume(try Direct.Wide.parseAsRoot(Wide.arguments)) }),
  ("direct-tree", { consume(try Direct.Tree.parseAsRoot(Tree.arguments)) }),
  (
    "direct-tree-nested",
    { consume(try Direct.Tree.parseAsRoot(Tree.nestedArguments)) }
  ),
  ("direct-wide-help", { consume(Direct.Wide.helpMessage(columns: 80)) }),
  ("direct-wide-error", { error(Direct.Wide.self, Direct.Wide.unknownOption) }),
  ("direct-tree-zsh", { consume(Direct.Tree.completionScript(for: .zsh)) }),
]

func measure(
  _ count: Int, _ body: () throws -> Void
) rethrows -> (instructions: UInt64, nanoseconds: UInt64) {
  let start = counters()
  for _ in 0..<count { try body() }
  let end = counters()
  return (
    (end.instructions - start.instructions) / UInt64(count),
    (end.nanoseconds - start.nanoseconds) / UInt64(count)
  )
}

// launch-probe                 the names of the cases
// launch-probe CASE            the first call and the second: instructions and
//                              nanoseconds of each (`Scripts/launch-cost` repeats it)
// launch-probe CASE COUNT      COUNT calls, for a profiler
let arguments = CommandLine.arguments
if arguments.count == 1 {
  for name in cases.map(\.name) { print(name) }
} else if let probe = cases.first(where: { $0.name == arguments[1] }) {
  if arguments.count > 2, let count = Int(arguments[2]) {
    for _ in 0..<count { try probe.run() }
  } else {
    _ = counters()
    let first = try measure(1, probe.run)
    let second = try measure(1, probe.run)
    print(
      first.instructions, first.nanoseconds, second.instructions,
      second.nanoseconds)
  }
} else {
  print("Unknown case '\(arguments[1])'.")
  exit(2)
}
#else
print("launch-probe reads Darwin's process counters.")
#endif
