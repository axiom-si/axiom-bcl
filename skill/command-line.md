# AXIOM CommandLine v2 Skill Document

```markdown
---
name: axiom-command-line
description: >
  Use this skill when writing, reviewing or debugging AXIOM or C/C++ command-line
  programs with the Axiom.BCL.CommandLine library and `axc cli`. Covers scibasic
  CLI v2 annotation conventions ([@cli], [@export_api], [@argument], [@execute_*]),
  typed parameter binding, parser rules, hooks, help/man output and C/C++ interop.
---
```

`Axiom.BCL.CommandLine` (`bcl/src/CommandLine/` (split by topic into `cli_*.axm` files)) is the AXIOM
counterpart of `Microsoft.VisualBasic.CommandLine` (scibasic.net), implementing
the **v2 architecture**: subcommands are ordinary AXIOM `defn`s with concrete
typed parameters, and their CLI metadata comes from annotations instead of
.NET reflection/XML comments. `axc cli` reads the annotations at compile time
and synthesizes a native dispatcher that calls into this library.

## When to Activate
- Building a new AXIOM command-line executable with subcommands and typed options.
- Porting a scibasic CLI v2 program to AXIOM, or exposing an AXIOM algorithm as a CLI.
- Parsing a command line, reading switches/`/@set` variables or rendering help from C/C++.

## Quick Start (AXIOM v2 CLI)

```lisp
(use io [println])
(use str [fmt])

[@cli "GreetTool" "A demonstration AXIOM CLI v2 program."]
(module greet_cli
  [@export_api "/greet"]
  [@description "Print a greeting."]
  [@usage "/greet --name <value> [--loud] [--times <int>]"]
  [@example "/greet --name Alice --loud --times 2"]
  [@note "Optional author comment shown in command help."]
  (defn greet
    ([@argument "--name" "Who to greet."] name Str)
    ([@argument "--loud" "Print in upper case."] loud Bool)
    ([@argument "--times" "Repeat count." 1] times Int)
    ([@argument "--title" "Optional title."] title (Opt Str))
    -> Int
    (let ((who (match title ((Some t) (fmt "{} {}" t name)) (None name)))
          (prefix (if loud "LOUD HELLO" "Hello")))
      (for (i (range 0 times)) (println (fmt "{}, {}!" prefix who)))
      0)))
```

Build and run from the repository root:

```bash
axc cli test/Valid/cli_v2_demo.axm --out cli_v2_demo.exe --emit-runner runner.axm
cli_v2_demo.exe /greet --name Alice --loud --times 2
cli_v2_demo.exe '?' /greet
cli_v2_demo.exe man
```

`axc cli` accepts `.axm` or `.axproj` input, generates the runner (optionally saved
with `--emit-runner <runner.axm>`), compiles it together with the `bcl/src/CommandLine/cli_*.axm` sources
and your sources, and emits `<stem>.cli.exe` next to the input unless `--out <exe>`
is given. `--ir-out <file.ll>` and `--diags=json` work like other `axc` commands.
The generated program defines `main`, so user sources must not define `main`.
If you save a runner with `--emit-runner` inside an `.axproj` directory, keep it
outside the project's `sources.include` globs (or exclude it) so it is not scanned
as a CLI container on the next build. When building with `axc build` instead of
`axc cli`, reference `bcl/src/CommandLine/CommandLine.axproj` and write the
entry/dispatch code manually (or include a saved `--emit-runner` source).

## Annotations

| Annotation | Target | Meaning |
|---|---|---|
| `[@cli "Tool" "Description"]` | `(module ...)` | CLI container marker (tool name + summary). Both arguments optional; default tool name is the input file/project name. |
| `[@export_api "/name"]` | command `defn` | Declares a subcommand. No argument defaults to `"/" + defn.Name`. The command name is matched case-insensitively. |
| `[@description "..."]` | command `defn` | Summary shown in the command list and `Information:` help line. |
| `[@usage "..."]` | command `defn` | Usage text after the program name; auto-derived from parameters when omitted. |
| `[@example "..."]` | command `defn` | Optional example line after the program name. |
| `[@note "..."]` | command `defn` | Optional author comment printed after command help. |
| `[@argument "--token" "description" [default]]` | parameter | Binds the parameter to a CLI token, documents it and optionally gives a default literal (making it optional). |
| `[@parameter "--alias"]` | parameter | Alias-only form (like scibasic `<Parameter>`), used when `[@argument]` is absent. |
| `[@execute_empty]` | `defn -> Int` (or `Unit`), no params | Hook invoked when no arguments are supplied (instead of the help summary). |
| `[@execute_file]` | `defn (path Str) -> Int` (or `Unit`) | Hook invoked when the unknown first token is an existing file or `http://`/`https://`/`ftp://` URL. |
| `[@execute_not_found]` | `defn (cmd Str) -> Int` (or `Unit`) | Hook invoked for an unknown non-file first token. |
| `[@execute_query]` | `defn (term Str) -> Int` (or `Unit`) | Hook invoked for `?`/`??`/`--help` when the first argument is not a known command. |

A defn cannot be both a command and a hook, and at most one hook of each kind is
allowed. Malformed CLI annotations produce `P0111` (see `axc explain P0111`).

## v2 Typed Parameter Binding

Supported parameter types: `Str`, `Int`, `F64`, `Bool` and nullable
`(Opt Str)`, `(Opt Int)`, `(Opt F64)`, `(Opt Bool)`.

| Parameter form | CLI behavior | Generated binding |
|---|---|---|
| `Str` / `Int` / `F64` without default | required argument | `cli_bind_str/int/f64` — traps with `missing the required argument(<token>) inside your commandline input!` if absent; traps on invalid `Int`/`F64` text |
| value type with `[@argument ... default]` | optional, uses default when absent | `cli_bind_*_or` with the literal default (`Str` quoted string, `Int` integer, `F64` floating literal) |
| `Bool` (default optional; `false` unless a default literal is supplied) | switch: bare `--flag` → `true`; `--flag=false`, `--flag false`, `--flag 0` → `false`; absent → default | `cli_bind_bool cli token default`; explicit values accept `true/false/1/0/yes/no/on/off` |
| `(Opt T)` | optional; `None` when absent | `cli_opt_str/int/f64/bool`; defaults are not allowed on `Opt` parameters |
| parameter without `[@argument]`/`[@parameter]` | token derived as `--` + parameter name with `_` → `-` (e.g. `data_dir` → `--data-dir`) | same rules as above |

Name matching follows scibasic v2: prefixes `--`, `-`, `/`, `\` are trimmed, `-`
in CLI tokens is matched as `_` (so `--aa-bb` binds to `aa_bb` and vice versa),
and matching is case-insensitive. A required parameter fails at invocation time
(not at startup), matching `APIDelegate.Execute`. `CommandLine`-style dynamic
access remains available inside commands through `cli_current`/`cli_get`.

## Parsing Rules (scibasic-compatible)

The parsed command line is a `(Map Str Str)` handle (opaque `void*` in C). Public
accessors hide the reserved `__*` metadata keys.

- **Tokenizer**: splits on whitespace (space/tab/CR/LF) outside double quotes;
  surrounding double quotes are stripped from each token. Single quotes are literal.
- **Assignments**: `key=value` (also `--key=value`, `/key=value`, `-k=v`) splits at
  the first `=` not preceded by `\` and not inside a URL (`http://`, `https://`, `ftp://`);
  tokens following `/@set` are not split.
- **Parameters vs switches**: after the command token, a token followed by a
  non-switch token is a parameter key (lower-cased, prefix kept) with that value.
  Bare switches (start with `-` or `/`, no spaces, not numeric, at most one `/`)
  are stored in `BoolFlags` (lower-cased). A lone positional token becomes
  `singleValue`.
- **Duplicate keys** trap with scibasic's `The command line switch key "..." is already been added!`
  message. Parameters are retained in order; `cli_tokens`/`cli_params` return all tokens.
- **`/@set` environment**: `/@set FOO=bar;MSG='hello;world'` defines variables
  (case-insensitive lookup, single quotes group `;`/`=`); value lookup via `cli_get`
  interpolates `$name` from these variables (`\$` escapes a dollar sign).
- **Lookup**: `cli_get(cli, "--name")` returns the value, `"TRUE"` for a bare switch,
  or `""` when absent. `cli_has_param`/`cli_has_flag`/`cli_has` test presence.
  `cli_require` traps when absent.

## Built-in Commands and Dispatch

Generated dispatchers handle these before user commands (user commands with the
same name take precedence):

- **No arguments**: invokes `[@execute_empty]` hook if present (its return value is
  the process exit code); otherwise prints the command summary and returns `0`.
- **`?`, `??`, `--help`**: with no extra parameter → command summary. With a first
  parameter: known command → command help; unknown + `[@execute_query]` → hook is
  called with the first parameter as its `term` (current CLI is set); unknown
  without hook → related suggestions or the `Bad command, no such a command named ...` message.
- **`??term`** (e.g. `??/greet`): command help for `term` if known, else suggestions.
- **`man`**: prints a Markdown manual (summary + all command helps) to stdout;
  `man --out <path>` writes the manual to `<path>` (prints `Manual saved: <path>`).
- **Unknown command**: if `[@execute_file]` exists and the token is an existing file
  or URL, the hook receives the path; else `[@execute_not_found]` receives the
  command token; else a suggestion list (`Levenshtein similarity > 0.3` or substring
  match against declared commands) or the bad-command message is printed and `0`
  is returned. Hook exit codes are passed through.
- **Exit codes**: command result (`Int`) is returned; `Unit` commands return `0`.
  Missing/invalid required arguments panic (exit code `1`) with a clear trap message.

Hooks receive only the path/command/query token; the full parsed command line is
available through the current-context API: `cli_current` (the Map),
`cli_current_get(name)`, `cli_current_has_flag(name)` (and all normal `cli_*`
accessors applied to `(cli_current)`).

## Library API (Axiom.BCL.CommandLine)

| Group | Functions |
|---|---|
| Parse | `cli_tokenize(text)`, `cli_parse_string(text)`, `cli_parse_argv(argv (Vec Str))`, `cli_parse_tokens(tokens)`, `cli_parse_os_argv()`, `cli_os_argv()`, `cli_os_arg_count()`, `cli_os_arg(i)` |
| Query | `cli_name`, `cli_raw`, `cli_tokens`, `cli_params`, `cli_param_names`, `cli_bool_flags`, `cli_single_value`, `cli_has_param`, `cli_has_flag`, `cli_has`, `cli_get`, `cli_get_or`, `cli_require` |
| Environment | `cli_env`, `cli_env_has`, `cli_env_names` |
| v2 binding | `cli_bind_str/int/f64/bool`, `cli_bind_str_or/int_or/f64_or`, `cli_opt_str/int/f64/bool`, `cli_parse_bool` |
| Names | `cli_trim_prefix`, `cli_normalize`, `cli_text_equals`, `cli_command_is`, `cli_first_param`, `cli_is_help_command`, `cli_is_double_query_command`, `cli_double_query_term`, `cli_is_possible_file` |
| Context | `cli_set_current`, `cli_current`, `cli_current_get`, `cli_current_has_flag` |
| Help | `cli_help_command`, `cli_help_arguments`, `cli_help_summary`, `cli_help_manual`, `cli_related_commands`, `cli_help_suggest` |

The prelude builtin `(command_line_args)` returns the process arguments after the
executable name as `(Vec Str)`; `cli_os_argv`/`cli_parse_os_argv` and the generated
`main` use it. `cli_parse_string`/`cli_parse_argv` are used for programmatic input.

## C / C++ Usage

The static library builds `Axiom.BCL.CommandLine.lib` and header
`Axiom.BCL.CommandLine.h` (also published to `dist/lib` and `dist/include` by
`scripts/publish-bcl.ps1`). `(Map Str Str)`, `(Vec Str)`, `(Opt T)` handles are
opaque `void*`; strings are UTF-8 `const char*` (do not free). Link with the same
clang/MSVC toolchain used by `axc`/C consumers.

```c
#include <stdio.h>
#include <string.h>
#include "Axiom.BCL.CommandLine.h"

int main(int argc, char** argv) {
    void* cli = axm_fn_cli_parse_os_argv();       /* scans process command line, skips argv[0] */
    if (strcmp(axm_fn_cli_name(cli), "/run") == 0) {
        const char* data = axm_fn_cli_get(cli, "--data");
        bool verbose = axm_fn_cli_has_flag(cli, "--verbose");
        int64_t steps = axm_fn_cli_bind_int_or(cli, "--steps", 10);
        printf("data=%s verbose=%d steps=%lld\n", data, verbose ? 1 : 0, (long long)steps);
        return 0;
    }
    printf("bad command: %s\n", axm_fn_cli_name(cli));
    return 1;
}
```

Build: `clang app.c -I dist/include dist/lib/Axiom.BCL.CommandLine.lib -o app.exe --target=x86_64-pc-windows-msvc`.
Programmatic parsing from C: `axm_fn_cli_parse_string("/run --x=1")`; all scalar
binding/getter/help helpers are exported with the same ABI as above. For C/C++,
typed command annotation code generation does not apply (annotations are parsed by
`axc cli` for AXIOM sources); C/C++ code uses the parser/binding/help API directly.

## Tests and Examples

- `test/Valid/cli_v2_demo.axm` — annotated demo built and exercised by `axc cli` (summary,
  command help, typed binding, defaults, nullable `Opt`, boolean forms, derived token, `man`).
- `test/Valid/cli_v2_hooks.axm` — `execute_empty`/`execute_file`/`execute_not_found`/`execute_query` hooks.
- `test/Valid/CliFrameworkAudit/CliFrameworkAudit.axproj` — DebugAudit suite for the BCL parser,
  typed binding, `/@set` environment interpolation, help/suggest and current-context APIs:
  `axc audit test/Valid/CliFrameworkAudit/CliFrameworkAudit.axproj --report report.json`.
- `test/run-tests.ps1` section 20 runs the build, audit and end-to-end CLI checks.

## Differences from sciBASIC.NET (Known Limitations)

- No runtime reflection or XML doc comments: annotations are the only metadata source;
  `axc cli` generates the dispatcher instead of `GetType(...).RunCLI(...)`.
- AXIOM has no exceptions: missing/invalid arguments and duplicate switches panic
  (trap to stderr, exit code 1) instead of throwing catchable exceptions.
- Hooks have simplified signatures (`Str` token or zero args) and read the full
  parsed command line through `cli_current*` instead of receiving a `CommandLine` object.
- Hidden commands `/i`, `/linux-bash`, `/cli.dev`, `??vars`, `??history` and `~` are not
  implemented (no REPL/reflection/process-environment helpers). `man` prints Markdown
  or writes via `--out` instead of launching a viewer/writing next to the executable.
- `/@set` variables are the only interpolation source (no `App.GetVariable` process env).
- Help formatting is scibasic-inspired, not byte-for-byte identical; `description`/
  `usage`/`example`/`note` annotations replace XML docs and `<Argument>` attributes.
- Parameter types are limited to `Str`, `Int`, `F64`, `Bool` and their `(Opt T)`
  forms (no `Integer`/`Double?` aliases; `Int` is the 64-bit AXIOM integer).
