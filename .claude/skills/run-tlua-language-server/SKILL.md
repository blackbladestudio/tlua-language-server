---
name: run-tlua-language-server
description: Build, run, test, and develop the tlua-language-server (forked from lua-language-server / LuaLS). Use when asked to build, start, test, or debug the language server, or add language features for .tlua files.
---

# run-tlua-language-server

This is a fork of [lua-language-server](https://github.com/LuaLS/lua-language-server) (LuaLS v3.17.1) being extended to support `.tlua` typed Lua files. It's an LSP server written in Lua (bootstrapped by a native C++ binary that embeds Lua 5.5). Communication is via JSON-RPC over stdin/stdout.

The driver script is `.claude/skills/run-tlua-language-server/smoke.sh`.

## Prerequisites

- **Visual Studio 2022/2026** with C/C++ workload (MSVC cl.exe)
- **Ninja** build system (in PATH)
- **Git** (submodules must be initialized)

## Setup (first time)

```bash
cd tlua-language-server
git submodule update --init --recursive
```

### Required patch: disable msvc_copydll

The `lm:msvc_copydll` directive in `make.lua` fails because luamake's internal vswhere integration doesn't work in this environment. Apply this patch before building:

In `make.lua`, comment out lines 75-78:

```lua
-- lm:msvc_copydll 'copy_vcrt' {
--     type = "vcrt",
--     outputs = "bin",
-- }
```

And remove the `windows` block from the `"all"` phony target (so it becomes just):

```lua
lm:phony "all" {
    deps = {
        "lua-language-server",
        "copy_lua-language-server",
        "copy_bootstrap",
    },
}
```

The VCRT DLLs are already in the system PATH on dev machines.

## Build

```bash
cd tlua-language-server
.claude/skills/run-tlua-language-server/smoke.sh build
```

This does two things:
1. Builds `3rd/luamake/luamake.exe` (the meta-build tool) if not present
2. Runs `luamake rebuild --compiler msvc` to produce `bin/lua-language-server.exe`

The `--compiler msvc` flag is essential — without it, luamake tries `gcc` which isn't installed.

## Run (agent path)

All commands assume `cd tlua-language-server` first.

### Start LSP and check initialize response

```bash
.claude/skills/run-tlua-language-server/smoke.sh lsp-init
```

Or with a custom rootUri:

```bash
.claude/skills/run-tlua-language-server/smoke.sh lsp-init "file:///D:/workspace/myproject"
```

### Run CLI diagnostics check on a file

```bash
.claude/skills/run-tlua-language-server/smoke.sh check script/core/definition.lua
```

### Run the full test suite

```bash
.claude/skills/run-tlua-language-server/smoke.sh test
```

### Run a specific test by name pattern

```bash
.claude/skills/run-tlua-language-server/smoke.sh test-name basic
.claude/skills/run-tlua-language-server/smoke.sh test-name definition
.claude/skills/run-tlua-language-server/smoke.sh test-name hover
.claude/skills/run-tlua-language-server/smoke.sh test-name completion
.claude/skills/run-tlua-language-server/smoke.sh test-name diagnostics
```

### Print server version

```bash
.claude/skills/run-tlua-language-server/smoke.sh version
```

### Start in raw LSP mode (for manual protocol testing)

```bash
.claude/skills/run-tlua-language-server/smoke.sh serve
```

Then send JSON-RPC messages via stdin.

## Direct invocation

```bash
# Version
bin/lua-language-server.exe --version

# Run tests
bin/lua-language-server.exe test.lua
bin/lua-language-server.exe test.lua --name=hover

# CLI check
bin/lua-language-server.exe --check <path>

# Start as LSP server (stdin/stdout)
bin/lua-language-server.exe
```

## Test structure

Tests live in `test/` and are run by `test.lua`. Each test module is loaded by name:

| Test module | Covers |
|------------|--------|
| `basic` | Text/string merging fundamentals |
| `parser_test` | AST, grammar, syntax checking |
| `definition` | Go-to-definition |
| `type_inference` | Type system resolution |
| `hover` | Hover information |
| `completion` | Autocompletion |
| `diagnostics` | Warning/error diagnostics |
| `references` | Find references |
| `rename` | Symbol renaming |
| `signature` | Signature help |
| `highlight` | Document highlights |
| `code_action` | Code actions |
| `inlay_hint` | Inlay hints |
| `full` | Full workspace self-diagnostics benchmark |
| `plugins.test` | Plugin system |
| `cli.test` | CLI commands |

To run a single test: `bin/lua-language-server.exe test.lua --name=<pattern>`

## Project architecture

```
tlua-language-server/
├── bin/                        # Built output (lua-language-server.exe + main.lua)
├── script/
│   ├── parser/                 # Lua parser (PEG-based via lpeglabel)
│   │   ├── compile.lua         #   Main parser compiler
│   │   ├── guide.lua           #   AST navigation utilities
│   │   ├── tokens.lua          #   Token definitions
│   │   └── luadoc.lua          #   ---@annotation parser
│   ├── core/                   # LSP feature implementations
│   │   ├── completion/         #   Autocompletion
│   │   ├── hover/              #   Hover info
│   │   ├── definition.lua      #   Go-to-definition
│   │   ├── diagnostics/        #   Diagnostic rules
│   │   └── ...
│   ├── vm/                     # Virtual machine / type inference
│   │   ├── compiler.lua        #   Type compiler
│   │   ├── type.lua            #   Type system
│   │   └── generic.lua         #   Generic type support
│   ├── provider/               # LSP protocol handler (routes requests)
│   │   └── provider.lua
│   ├── workspace/              # Workspace management
│   └── config/                 # Settings system
├── test/                       # Test modules (mirroring script/core/)
├── meta/                       # Built-in type definitions (Lua std lib)
├── locale/                     # Translations
├── 3rd/                        # Dependencies
│   ├── bee.lua/                #   Cross-platform Lua runtime extensions
│   ├── luamake/                #   Build system
│   ├── lpeglabel/              #   PEG parser library
│   └── EmmyLuaCodeStyle/       #   Code formatter
├── make.lua                    # Build configuration (for luamake)
├── main.lua                    # Server entry point
└── test.lua                    # Test runner entry point
```

## Key development paths

### Adding .tlua type syntax support

The parser is in `script/parser/compile.lua` (PEG grammar). Type annotations currently use `---@` doc comments. To add inline type syntax:
1. Modify the PEG grammar in `compile.lua`
2. Handle new AST nodes in `script/vm/compiler.lua`
3. Add tests in `test/` mirroring the feature

### Adding new diagnostics

1. Add a rule in `script/core/diagnostics/`
2. Register it in the diagnostics index
3. Add tests in `test/diagnostics/`

### Adding completion items

1. Modify `script/core/completion/completion.lua`
2. Add tests in `test/completion/`

## Gotchas

- **`--compiler msvc` is mandatory** when running `luamake rebuild`. Without it, luamake defaults to `gcc` which isn't installed. The smoke.sh handles this.
- **`msvc_copydll` breaks luamake** — the `make.lua` patch (see Setup) is required. Without it, luamake errors with `'all': deps 'copy_vcrt' undefine`.
- **luamake build step 56/57 always "FAILED"** during `compile/build.bat` — this is a post-build lua forwarding + test step that fails due to path issues. The actual `luamake.exe` binary (step 55) is built correctly. Ignore these errors.
- **Test output is in Chinese** (测试 = "test", 用时 = "time elapsed", 测试完成 = "test complete"). Look for `test finish.` at the end to confirm success.
- **Full test suite takes ~45s** — the `full` test (~34s) runs self-diagnostics on the entire codebase. Use `--name=` to run individual tests during development.
- **The server uses Lua 5.5** internally (via bee.lua). The `lm.lua = '55'` in make.lua sets this. Don't confuse the server's runtime Lua version with the Lua versions it analyzes.
- **`build/bin/` vs `bin/`**: luamake puts raw output in `build/bin/`, then copies to `bin/`. Always use `bin/lua-language-server.exe` to run.

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `'all': deps 'copy_vcrt' undefine` | Apply the make.lua patch (comment out `msvc_copydll` and remove windows deps) |
| `CreateProcess failed` during luamake build steps 56-57 | Expected. The `luamake.exe` binary is already built at step 55. |
| `gcc: CreateProcess failed` during main build | Missing `--compiler msvc` flag — luamake is trying gcc |
| `LNK4044: unrecognized option /Wl,--out-implib` | Harmless linker warning. Build still succeeds. |
| Server responds only with `$/hello` | That's the first notification; wait 1-2s for the full initialize response |
| Tests show Chinese output | Normal — test.lua hardcodes Chinese locale. Check for `test finish.` at the end |
