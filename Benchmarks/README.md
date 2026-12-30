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

## Results, 2026-12-30: `combined` and `unwrap` merged

Apple M3 Ultra, macOS 27.3.1, Swift 6.4.4. "Before" is the fork's `combined` branch at f07909c, which had its own `@DirectParsing`. The first parse in a
process (`launch-cost`, millions of instructions), and what `behavior-dump` prints is the same, 592,754 lines:

| Case | Before | After | Before, `@DirectParsing` | After |
|---|---:|---:|---:|---:|
| Two options | 2.63 | 2.06 | 1.55 | 0.86 |
| Thirty options | 5.12 | 3.60 | 2.35 | 1.28 |
| A subcommand with option groups | 10.21 | 4.27 | 5.01 | 2.54 |
| Help, thirty options | 5.87 | 4.55 | 4.31 | 2.84 |
| An unknown option, thirty options | 7.87 | 5.71 | 4.99 | 3.34 |
| A zsh completion script | 13.58 | 7.30 | 11.12 | 5.91 |

## Results, 2026-12-22

Apple M3 Ultra, macOS 27.3.1, Swift 6.4.4. "Before" is the fork's `unwrap`
branch at 1f4b386, which already builds each command's arguments once, skips the
completion script's parsers, and converts names by their bytes.

The first parse in a process (`launch-cost`, millions of instructions):

| Case | Before | After | With `@DirectParsing` |
|---|---:|---:|---:|
| Two options | 2.79 | 2.04 | 0.84 |
| Thirty options | 5.56 | 3.59 | 1.27 |
| A subcommand with option groups | 11.42 | 4.28 | 2.54 |
| Help, thirty options | 8.40 | 4.58 | 2.92 |
| An unknown option, thirty options | 11.99 | 5.69 | 3.33 |
| A zsh completion script | | 7.34 | 5.99 |

Repeated parses (package-benchmark, median instructions and mallocs):

| Case | Before | After | With `@DirectParsing` |
|---|---:|---:|---:|
| Two options | 396 K, 128 | 169 K, 39 | 100 K, 26 |
| Thirty options | 2.92 M, 784 | 1.54 M, 230 | 0.48 M, 100 |
| A subcommand with option groups | 8.46 M, 2,649 | 1.33 M, 287 | 0.78 M, 195 |
| Help, thirty options | 6.51 M, 1,745 | 2.42 M, 754 | |
| An unknown option, thirty options | 10.0 M, 2,821 | 3.48 M, 528 | |
| A zsh completion script | 23.0 M, 3,842 | 5.18 M, 1,450 | |
| 10,000 files | 2.39 s | 4.5 ms | |
| 10,000 `--define` options | 4.66 s | 6.3 ms | |

What the first parse taught:

- Adding a field to `ArgumentSet` can cost more than what it saves. An optional
  existential there cost 0.12–0.19 M instructions, because copying the set then
  needs that type, which the runtime has to make. A class reference doesn't.
- A cast to a protocol searches every loaded image the first time. Pass the
  value on with the type it had instead.
- Making definitions wait until they're needed has a fixed cost the first time,
  about 0.04 M, so types with fewer than eight properties don't.
- Inlining into clients has little left to give. Compiled as one module with its
  commands, the library takes 0 to 4% fewer instructions for a first parse without
  the macro, and 12% fewer for a wide command with it. Only the thin layer that
  the macro's code calls is `@inlinable`, which gets about half of the latter.
