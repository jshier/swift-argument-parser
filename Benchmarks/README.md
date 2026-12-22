# Benchmarks

A package of its own, so that the library doesn't depend on
[package-benchmark](https://github.com/ordo-one/benchmark). Run everything from
this directory.

| What | Command |
|---|---|
| Repeated parses, help, errors, completions | `swift package --disable-sandbox benchmark` |
| Save a baseline, and compare two | `… benchmark baseline update NAME`, `… benchmark baseline compare A B` |
| Check allocations against `Thresholds/` | `… benchmark thresholds check` |
| What the first parse in a process costs | `swift build -c release --product launch-probe`, then `Scripts/launch-cost PROBE…` |
| Whether two versions behave alike | `swift run -c release behavior-dump > new.txt`, the same in the other checkout, and `diff` |

`launch-cost` takes several probes, such as one from another checkout, and
alternates between them. Most programs parse their arguments once, so the first
parse is the number that matters most, and most of it is the Swift runtime
finding conformances and making generic types for the first time. The repeated
benchmarks don't show any of that.

`behavior-dump` prints what thousands of command lines give: parsed values,
errors, help, usage, and completion scripts. `behavior-dump 1500 --direct` uses
the commands with `@DirectParsing`, and differs only in the names of modules.

`DirectBenchmarkCommands` is made from `BenchmarkCommands` by
`Scripts/direct-commands`; run it after changing a command.

## Results, 2026-12-22

Apple M3 Ultra, macOS 27.3.1, Swift 6.4.4. "Before" is the fork's `unwrap`
branch at 1f4b386, which already builds each command's arguments once, skips the
completion script's parsers, and converts names by their bytes.

The first parse in a process (`launch-cost`, millions of instructions):

| Case | Before | After | With `@DirectParsing` |
|---|---:|---:|---:|
| Two options | 2.79 | 2.04 | 0.98 |
| Thirty options | 5.56 | 3.60 | 1.67 |
| A subcommand with option groups | 11.42 | 4.28 | 2.64 |
| Help, thirty options | 8.40 | 4.61 | 2.96 |
| An unknown option, thirty options | 11.99 | 5.68 | 3.57 |

Repeated parses (package-benchmark, median):

| Case | Before | After | With `@DirectParsing` |
|---|---:|---:|---:|
| Two options | 396 K, 128 mallocs | 169 K, 40 | 105 K, 28 |
| Thirty options | 2.92 M, 784 | 1.53 M, 235 | 0.80 M, 189 |
| A subcommand with option groups | 8.46 M, 2,649 | 1.33 M, 289 | 0.84 M, 216 |
| Help, thirty options | 6.51 M, 1,745 | 2.43 M, 759 | |
| An unknown option, thirty options | 10.0 M, 2,821 | 3.49 M, 537 | |
| 10,000 files | 2.39 s | 4.5 ms | |
| 10,000 `--define` options | 4.66 s | 6.3 ms | |
