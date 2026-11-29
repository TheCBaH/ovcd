# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
make deps             # install opam dependencies, pinning fst and unlz4
make                  # build
make test             # run all tests
make update-tests     # run tests and auto-promote expected outputs
make benchmark        # benchmark on large real-world VCD files
make format           # auto-format with ocamlformat
make utop             # REPL with the library loaded
```

All make targets wrap `opam exec -- dune`. To run a single test:

```bash
opam exec -- dune runtest test/resolve.t      # one cram file
opam exec -- dune runtest test/test_vcd.ml    # one inline-test module
```

## Architecture

Two-phase parsing: the **header** is parsed eagerly by Menhir and produces `Ovcd.Ast.header` (a scope tree of `scope_node` / `var_decl`); **simulation events** stream lazily as `Ovcd.Ast.event Seq.t` via a second ocamllex entry point, so large files are never fully buffered.

`ovcd_types.ml` defines four opaque modules — `ID`, `Reference`, `Timestamp`, `Value`. The non-obvious one: `Reference.t` is a **reversed** string list; `to_string` reverses and joins with `.`.

`Ovcd.Vcd.Resolver` maps between IDs and hierarchical references: an `ID_map` of entries (`fold` visits them in ID order), plus a hash table from `Reference.t` to its IDs (most recent first) for `find_id` (last declared) and `find_ids` (all, in declaration order); the path ignores the declared index, so `display_name` appends it when more than one ID shares the path. The ordered path maps that `find_all` range-queries by prefix or suffix are built on the first such query. `entry` is opaque — use `entry_id` / `entry_references` or `fold`. For aliased signals (same ID in multiple scopes), the entry has one `size`, from the first declaration, and all the references.

FST input is `lib/fst/ovcd_fst.ml` (library `ovcd.fst`, on [ocaml-fst](https://github.com/TheCBaH/ocaml-fst)): it builds the same `Ovcd.Vcd.parse_result` from an FST, decoding one FST block per pull, and must match parsing `fst2vcd -e` output (`test/fst.t`, `test/fst_equal.ml`). `Ovcd_fst.open_file` picks VCD or FST by content. `simulation` is a `Seq.once`: a second traversal raises `Seq.Forced_twice`. It reads through `Fst.Vcd.reader`: ovcd maps the sink calls to events (a total byte map for scalars) and builds the header from the reader's first step. `Ovcd_fst.File` is a handle that caches the header: its `stream` borrows it, and a new `stream` or `close` invalidates earlier streams; `parse_file`, `open_file` and `open_at` own a private handle and close it at the end of the sequence or when a pull raises. A caller that may stop early uses `Ovcd.Vcd.with_file` / `Ovcd_fst.with_file`, as the tools do.

Errors are typed (`lib/error.ml`, exported as `Ovcd.Error` and `Ovcd.Vcd.Error`): the lexer and grammar raise the internal `Error.Located` with a position, `Ovcd.Vcd` turns it into `Ovcd.Vcd.Error.E`, and every entry point raises `E` or has a `*_result` variant; `Failure`, `Sys_error` and `Invalid_argument` must not escape (`Ovcd_util.parse_range` is the one `Failure` left, a CLI argument parser). The tools print errors with `Ovcd_util.error_message`.

`Ovcd.Vcd.Stateful.stream` yields events carrying `kind`: `` `Snapshot`` for the full state reported when a `ranges` interval is entered, `` `Delta`` otherwise. Dump-block values update `state` but never appear in `changes`. A stream with changes but no timestamp yields them at time 0.

The public API is `lib/vcd.ml` / `lib/vcd.mli` and `lib/fst/ovcd_fst.mli`. Everything else in `lib/` is internal.

## Tests

`test/test_*.ml` — inline expect-tests (`ppx_expect` / `ppx_inline_test`).
`test/*.t` — cram tests that drive the `vcd_dump` binary against real VCD files in `test-data/` (git submodules).

When adding a cram case, write the command with no expected output and run `make update-tests` to fill it in automatically.

## Approach

**Run `make format` before every commit.** ocamlformat is the enforced style; unformatted diffs will be rejected.

**State tradeoffs before changing API surface.** This library deliberately keeps `entry` opaque and exposes `fold` rather than raw map access. When adding public API, name the tradeoff explicitly before implementing.

**Surgical edits.** Match existing style; don't clean up adjacent code unless it is directly affected by your change.

**Keep list entries alphabetically sorted.** When adding to a list (e.g. `modules`/`libraries`/`deps` in `dune` files, or similar enumerations), insert the new entry in alphabetical order rather than appending; sort the surrounding list if it makes the addition coherent.

**Surface confusion early.** If a request has multiple valid interpretations (e.g. whether a new accessor belongs on `Resolver` or `Ovcd_types`), ask before implementing.
