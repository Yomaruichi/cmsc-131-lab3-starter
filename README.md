<!--no-pdf-->
# CMSC 131 Lab 3 Starter

[![lab3-checks](https://github.com/WhiteLicorice/cmsc-131-lab3-starter/actions/workflows/test.yml/badge.svg)](https://github.com/WhiteLicorice/cmsc-131-lab3-starter/actions/workflows/test.yml)

A grep clone whose correctness is agreement with `grep` itself, byte for byte. The manual is the assignment. This file is the repository's own notes.

## Layout

```text
Makefile            platform preamble and build rules
driver.c            provided: file reading, the line loop, and output
cdecl.h             provided: the cdecl macros for the C boundary
args.asm            yours
match.asm           yours
lines.asm           yours
fmt.asm             yours
run_tests.sh        provided: the correctness gate
contract_test.c     provided: the second pass, in C
contract_regs.asm   provided: register checks for contract_test
LICENSE             provided: the repository licence
tests/              provided: the test corpus
```

## What to Run

On Windows, run these commands in Git Bash, the shell from Block 1. In that
shell, `make` is your alias for `mingw32-make`. On Linux, use
your terminal.

```bash
make
make check
```

`make` builds `rengrep` and `contract_test`. `make check` builds both, then
runs `./run_tests.sh`, which reports each test and exits nonzero when any
of them differ.

The first `make check` takes the longest, often more than a minute on
Windows. It saves the output of your installed `grep` in `.grep-cache`, and
later runs read that saved output. A change to your `grep`, `run_tests.sh`,
or a test file makes the next run save the output again.

The gate has two passes. The first runs your tool and `grep` with the same
arguments and compares the two outputs byte for byte. It does that across
all 32 flag subsets, 7 patterns, and 6 files: 1344 comparisons. The second
is `contract_test`. It calls the four routines directly. It checks the
capacity argument, the boundary rules, the formatter, the parser, and the
register discipline. Both passes run every time, because each one catches
what the other cannot.

## Reading a First Run

The assembly files ship as stubs that assemble and link as-is, so the build
works before you write any code. Right now the parser stub exits 2 for
every command. The gate requires exit 0 for a valid invocation, so all
1345 checks fail. That red run is the correct starting state for a starter.
Expect the first passing cells once `args.asm` and `lines.asm` are in
place, and the badge turns green when the matching and formatting routines
are done.

The provided files are fixtures. The grader compares your fork against the
starter. An edit to `driver.c`, `Makefile`, `run_tests.sh`, or a `tests/`
file appears as a diff in the open.

## Documentation

The three sections at the end of this file are yours. Complete Design Notes
and Subsystem Ownership before the Week 1 progress report. Complete Quirks
and Issues before the Week 3 progress report. Each section says what it
needs. Leave the rest of this file as it is.

---

## Design Notes

### Problem analysis

`rengrep` finds a literal pattern in each line of a file. The test oracle is
`LC_ALL=C grep -F` with the same flags, pattern, and file. The test script
compares the output bytes after accounting for Windows line endings.

| Flag | Effect |
|---|---|
| `-n` | Prefix each selected line with its 1-based line number and a colon. |
| `-c` | Print the count of selected lines. This takes precedence over `-n`. |
| `-v` | Select lines that fail the match. |
| `-i` | Compare ASCII letters without regard to case. |
| `-w` | Require non-word bytes or line edges on both sides of the match. Word bytes are ASCII letters, digits, and `_`. |

For example, the pattern `cat` matches `concatenate` in an ordinary
search. With `-w`, it matches `the cat sat` and skips `concatenate`.

### Solution architecture

The C driver calls `parse_args`, reads the file into one buffer, then calls
`index_lines`. It passes each line's buffer slice to `line_matches`, applies
`-v` when requested, and uses `int_to_dec` for line numbers and counts.

| Routine | Work and registers |
|---|---|
| `parse_args` | The planned parser looks up each grouped flag byte in `ncviw` with `repne scasb`. `AL` holds the byte, `EDI` scans the table, and `4 - ECX` gives the index on a hit. That index selects the flag bit. `EAX` returns the status. |
| `index_lines` | `ESI` and `EDI` hold the input and output bases. `EDX` advances through the file, `EBX` saves the current line start, and `ECX` counts its bytes up to LF or end of input. Each entry stores the offset and length as two 32-bit integers. `EAX` counts the entries and the scan stops at `max`. |
| `line_matches` | The planned matcher shares one candidate loop from 0 through `linelen - patlen` using a signed bound. On the exact path, `ESI` and `EDI` point at the line and pattern bytes, and `ECX` counts bytes for `repe cmpsb`. The folding path compares folded bytes in registers. `EAX` returns the match result. |
| `int_to_dec` | The planned formatter divides the value in `EAX` by 10 in `EBX` and stacks the remainders from `EDX`. `ECX` counts the digits, `EDI` points to the output, and `EAX` returns the count. |

All four routines follow 32-bit cdecl, preserving `EBX`, `ESI`, `EDI`, and
`EBP` and restoring the stack. The parser and matcher clear the direction
flag before scanning forward with string instructions.

### Timeline

Estimated milestones for implementation, verification, and defense.

| Week | Goal | Owner |
|---|---|---|
| 1 | Finish line indexing and the README design notes. Implement flag parsing. | Members A and C |
| 2 | Finish matching, including case folding, word boundaries, and empty patterns. | Member B |
| 3 | Finish decimal formatting, run the full grep comparison and contract checks, and update Quirks and Issues. | Member C for formatting, all members for checks, Member A for the README |
| 4 | Defense. Each member explains the matching loop and its signed bound. | All members |

## Subsystem Ownership

| Subsystem | Owner |
|---|---|
| Buffering and lines (`lines.asm`) and README notes | Member A |
| Matching (`match.asm`) | Member B |
| Formatting and flags (`fmt.asm`, `args.asm`, and extra tests) | Member C |

## Quirks and Issues

### Known issues

- The full program is pending integration. `parse_args`, `line_matches`, and
  `int_to_dec` are still starter stubs. `parse_args` returns `-1`, so the
  driver prints its usage message before line indexing can run. All 13 direct
  `index_lines` checks pass, including the register check.

### Quirks

- An empty file yields zero entries. A newline on its own yields a
  zero-length line, and a final newline closes the current line without
  creating another one. The scan can start a line only while bytes remain.
- A final line without LF gets an entry for its remaining bytes. The C
  driver adds an output newline when printing that line, matching the
  oracle's output for an unterminated input line.
- `max` caps the number of output entries. A capacity of zero returns
  immediately. When the last slot is filled, scanning stops at that line.
- With `-cv` and an empty pattern, the supplied driver exits before printing
  the count to match `grep`'s empty output. Adding `-w` uses the ordinary
  count path.
