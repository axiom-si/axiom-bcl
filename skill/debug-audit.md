# AXIOM DebugAudit Skill Document

```markdown
---
name: axiom-debug-audit
description: >
  Use this skill when writing, running or debugging AXIOM (.axm) tests with the
  Axiom.BCL.DebugAudit static library, [@test] custom annotations, axc audit,
  variable captures, assertions, timing scopes, or JSON audit reports.
---
```

`Axiom.BCL.DebugAudit` (`bcl/src/DebugAudit/`, split by topic into `audit_*.axm` files) is the AXIOM counterpart of
`Microsoft.VisualBasic.ApplicationServices.Debugging.DebugAudit` in scibASIC# / .NET.
It is a pure-AXIOM static library that depends on `Axiom.BCL.Json` (`bcl/src/Json/`, split by topic into `json_*.axm` files)
for JSON report generation.

## When to Activate
- Writing automated tests for AXIOM algorithms, BCL libraries or demo programs.
- Diagnosing an AXIOM program with variable snapshots, non-fatal assertions, marks or timing scopes.
- Exporting structured JSON test reports for agent-driven development loops.

## Quick Start: `axc audit`
Run from the `axiom-lang` repository root (or set `AXIOM_BCL_DIR` to the folder containing `bcl/src`):

```bash
axc audit test/Valid/debug_audit_selfcheck.axm
axc audit test/Valid/debug_audit_selfcheck.axm --report report.json --emit-runner runner.axm
axc audit demo/SomeLib/SomeLib.axproj --report report.json --diags=json
```

`axc audit` performs compile-time test discovery (replacing .NET reflection):
1. Parses all `.axm` sources of the file or `.axproj` project and collects `[@name ...]` annotations.
   For an `.axproj`, the `.axm` sources of its `references` (recursively, e.g. `Axiom.BCL.Xml`,
   `Axiom.BCL.Html`, `Axiom.BCL.Yaml`) are included automatically and deduplicated.
2. Synthesizes an AXIOM `main` that calls every `[@test]` function, plus `[@audit_setup]` /
   `[@audit_teardown]` hooks, skipping any function carrying `[@audit_skip]`.
3. Compiles the user sources together with the referenced BCL sources, `bcl/src/Json/` (`json_*.axm` topic files),
   `bcl/src/DebugAudit/` (`audit_*.axm` topic files) and the generated runner into one executable.
4. Runs it: prints `DebugAudit.Dump` to stdout and writes the JSON report if `--report` is given.
   Exit code is `0` when `failureCount = 0`, `1` otherwise.

Options: `--report <path>`, `--out <exe>`, `--ir-out <file.ll>`, `--emit-runner <file.axm>`,
`--release` (disables `DEBUG`), `--define <SYMBOL>` (additional conditional symbols), `--diags=json`.
`axc audit` defines `DEBUG` by default so `[@conditional "DEBUG"]` calls are active.
The generated runner defines `main`, so audit target sources must not define `main` themselves.

## Annotation Conventions
Annotations are **symbol metadata**, not comments: `[@name "optional content data"]` is written
immediately before a symbol or inside a parameter/binding/field list, and is preserved in the AST
and in `axc --annotations` JSON manifests.

| Annotation | Target | Meaning |
|---|---|---|
| `[@test "title"]` | zero-arg `defn` returning `Bool` or `Unit` | Discovered by `axc audit`. `Bool` tests are wrapped in `debug_audit_check_always`; `Unit` tests are called directly and report their own assertions. |
| `[@audit_setup]` | zero-arg `defn` | Called once before all tests. |
| `[@audit_teardown]` | zero-arg `defn` | Called once after all tests. |
| `[@audit_skip "reason"]` | `defn` | Excludes the target from `axc audit`. |

## The 5 Compiler-Active Annotations (.NET Attribute Equivalents)
`DebugAudit.vb` uses five .NET custom attributes (see `G:\GCModeller\...\Debugger\readme.md`).
AXIOM reproduces all five with annotations; the compiler enforces them at call sites:

| .NET attribute | AXIOM annotation | AXIOM semantics |
|---|---|---|
| `<Conditional("DEBUG")>` | `[@conditional "DEBUG"]` on `defn -> Unit` | When `DEBUG` is not defined by `--define`, the compiler removes **all direct calls and their argument evaluation** (default Release semantics; `axc audit` defines `DEBUG`). Non-conditional `*_always` / `*_as` overloads remain available to hosts and the runner. |
| `<CallerArgumentExpression("p")>` | `[@caller_arg "p"]` on a trailing `Str` parameter | Injects the source text of the argument passed to parameter `p`, fallback `"<unknown>"`. |
| `<CallerFilePath>` | `[@caller_file]` on a trailing `Str` parameter | Injects the call-site file path, fallback `"<unknown>"`. |
| `<CallerLineNumber>` | `[@caller_line]` on a trailing `Int` parameter | Injects the call-site 1-based line, fallback `-1`. |
| `<CallerMemberName>` | `[@caller_member]` on a trailing `Str` parameter | Injects the name of the enclosing `defn` (or `"<top-level>"`), fallback `"<unknown>"`. |

Caller-info annotations must be on **trailing** parameters of a `defn` and match `Str`/`Int`.
At a direct call, omitted trailing arguments are filled with compiler-computed literals; explicitly
supplied arguments are never overwritten. Invalid targets produce `P0110`.

## DebugAudit API
State is module-level and lives for the process lifetime; the event buffer is bounded by
`max_events` (default 256), dropping the oldest records on overflow. On success `test`/`require`
return immediately without allocation or logging.

| Function | Semantics |
|---|---|
| `debug_audit_capture(value Str)` | `[@caller_arg "value"]` captures the expression text as key and `(json_quote (audit_truncate (str value)))` as value (512-char truncation); trailing caller info is injected. Empty key is ignored. |
| `debug_audit_capture_as(name Str value Str)` | Unconditional overload for host/script code (mirrors .NET `Capture(name, val)`). |
| `debug_audit_snapshot(keys (Vec Str) values (Vec Str))` | Atomically replaces the captures map and emits a `Capture` event. |
| `debug_audit_check(flag Bool)` | `[@conditional "DEBUG"]`; on failure records a `wrn` Assertion event and prints `[audit] ...` to stderr; does not throw unless `throw_on_failure` is set. Use `debug_audit_check_always(flag Bool msg Str)` for Release-safe checks. |
| `debug_audit_test(flag Bool) -> Bool` | Non-conditional; returns `Bool`, records failure without throwing (Release-safe). |
| `debug_audit_require(flag Bool) -> Bool` | Non-conditional; panics on failure (AXIOM has no exceptions). |
| `debug_audit_are_equal(expected Str actual Str) -> Bool` | Compares canonical strings; on mismatch records `"expected '...' but actually is '...'"` with `@caller_arg "actual"` expression text. |
| `debug_audit_watch_begin(name Str) -> Int`, `debug_audit_watch_end` | Nested monotonic `now_ms` timer scopes; ending a scope merges scope captures and emits a `debug` Scope event with `elapsedMs`. Must be paired explicitly. |
| `debug_audit_mark(name Str value Str)` | Emits an `inf` Mark event (optionally with a value). |
| `debug_audit_failure_count`, `debug_audit_last_failure`, `debug_audit_records`, `debug_audit_captures` | State queries. |
| `debug_audit_set_max_events(n Int)`, `debug_audit_set_throw_on_failure(flag Bool)`, `debug_audit_clear_captures`, `debug_audit_reset` | State controls. |
| `debug_audit_dump(includeRecords Bool) -> Str` | Plain-text table report with header `DebugAudit: N capture(s), N failure(s), N record(s)`. |
| `debug_audit_to_json -> Str`, `debug_audit_save_report(path Str)` | Structured JSON report; empty path is a no-op. |

## JSON Report Schema
```json
{
  "captures": { "(str value)": "\"42\"" },
  "failureCount": 0,
  "records": [
    {
      "time": "6484505",
      "kind": "Assertion",
      "level": "wrn",
      "expression": "(= 1 2)",
      "message": "Assertion failed: (= 1 2)",
      "sourceFile": "test/Valid/debug_audit_failure.axm",
      "line": 2,
      "member": "failing_test",
      "threadId": 0,
      "elapsedMs": 0.0,
      "succeeded": false
    }
  ]
}
```
`time` is a monotonic millisecond counter (`now_ms`), not an ISO-8601 wall-clock timestamp.
`records` order is chronological; `kind` ∈ `Capture | Assertion | Scope | Mark`,
`level` ∈ `inf | wrn | debug`. The JSON is generated by `Axiom.BCL.Json` and can be parsed
back in AXIOM with `json_parse` / `json_get` or by any standard JSON tool.

## Complete Example
```lisp
[@test "addition identity"]
(defn test_add_identity -> Bool
  (debug_audit_check (= (+ 1 2) 3))       ; eliminated in Release; active in axc audit
  (debug_audit_test (= (* 2 3) 6))        ; always active
  (debug_audit_are_equal "3" (str (+ 1 2)))
  (let ((value 42))
    (debug_audit_capture (str value))     ; captures key "(str value)" -> "\"42\""
    (debug_audit_watch_begin "compute")
    (debug_audit_mark "step" "done")
    (debug_audit_watch_end))
  true)
```
Run with `axc audit my_tests.axm --report report.json`. To compile a standalone executable
manually with Debug semantics, pass `--define DEBUG` and compile the `bcl/src/Json/json_*.axm` + `bcl/src/DebugAudit/audit_*.axm` sources together with your source.

## Known Limitations
- AXIOM has no exceptions, RAII/`IDisposable`, or threads: `require` uses `panic`,
  `Watch` requires explicit `debug_audit_watch_begin`/`debug_audit_watch_end` pairing,
  and `CheckThrows` from .NET has no equivalent (validate trap conditions using `Opt`/`Res`
  or explicit predicates instead).
- `capture` / `are_equal` / `snapshot` operate on `Str` values; call `(str x)` for numeric or
  structured values. `ValueText` truncation is 512 characters.
- `debug_audit_save_report` writes with `write_file` and traps on I/O errors; it does not
  swallow errors like the .NET `SaveReport`.
- `axc audit` generates `main`; keep audit target files free of a top-level `main` definition.
- Caller-info injection (`[@caller_arg]`, `[@caller_file]`, ...) happens only when the annotated
  `defn` and its call site are compiled in the same compilation unit. `axc audit` compiles all
  sources together (including referenced BCL sources), so this works for `debug_audit_*` calls;
  a plain `axc build` of a consumer project that references an already-compiled BCL library must
  pass all parameters explicitly.
- Example multi-library suite: `axc audit test/Valid/BclFormatsAudit/BclFormatsAudit.axproj --report report.json`
  exercises `Axiom.BCL.Xml`, `Axiom.BCL.Html` and `Axiom.BCL.Yaml` through DebugAudit tests.
- To build the libraries standalone: `axc build bcl/src/Json/Json.axproj` and
  `axc build bcl/src/DebugAudit/DebugAudit.axproj`.
