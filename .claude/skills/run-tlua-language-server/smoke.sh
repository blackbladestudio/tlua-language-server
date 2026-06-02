#!/usr/bin/env bash
# smoke.sh — Build, run, and test the lua-language-server (tlua fork)
#
# Usage:
#   .claude/skills/run-tlua-language-server/smoke.sh [command]
#
# Commands:
#   build           Build with luamake (MSVC + Ninja)
#   build-luamake   Build just the luamake tool (prerequisite)
#   test            Run the full test suite
#   test-name <pat> Run tests matching pattern
#   check <path>    Run the server's CLI check on a file/directory
#   lsp-init <uri>  Start LSP, send initialize, print capabilities
#   lsp-diag <file> Open a file via LSP, get diagnostics
#   serve           Start language server (foreground, stdin/stdout LSP)
#   version         Print server version
#   clean           Remove build artifacts
#   all             Build + test (default)
#
# All paths relative to tlua-language-server/ project root.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
cd "$PROJECT_ROOT"

BIN="bin/lua-language-server.exe"
LUAMAKE="3rd/luamake/luamake.exe"

# ----------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------

ensure_built() {
  if [[ ! -f "$BIN" ]]; then
    echo "ERROR: $BIN not found. Run 'smoke.sh build' first." >&2
    exit 1
  fi
}

# Send an LSP JSON-RPC message via stdin
# Usage: lsp_msg '{"method":"...","params":...}'
lsp_request() {
  local body="$1"
  local len=${#body}
  printf "Content-Length: %d\r\n\r\n%s" "$len" "$body"
}

# ----------------------------------------------------------------
# Commands
# ----------------------------------------------------------------

do_build_luamake() {
  echo "=== Building luamake ==="
  cd 3rd/luamake
  cmd.exe //c "compile\build.bat" 2>&1 | grep -v "^$" | tail -5
  cd "$PROJECT_ROOT"
  if [[ -f "$LUAMAKE" ]]; then
    echo "luamake built: $LUAMAKE"
  else
    echo "ERROR: luamake build failed" >&2
    exit 1
  fi
}

do_build() {
  echo "=== Building lua-language-server ==="
  if [[ ! -f "$LUAMAKE" ]]; then
    do_build_luamake
  fi
  "$LUAMAKE" rebuild --compiler msvc 2>&1 | grep -E "(Link|FAILED|error|Copy|ninja:)" | tail -20
  if [[ -f "$BIN" ]]; then
    echo ""
    echo "Built: $BIN"
    echo "Version: $($BIN --version 2>&1)"
    echo "=== Build complete ==="
  else
    echo "ERROR: Build failed — $BIN not found" >&2
    exit 1
  fi
}

do_test() {
  ensure_built
  echo "=== Running test suite ==="
  "$BIN" test.lua 2>&1
  echo ""
  echo "=== Tests complete ==="
}

do_test_name() {
  ensure_built
  if [[ $# -lt 1 ]]; then
    echo "Usage: smoke.sh test-name <pattern>" >&2
    echo "Examples: basic, definition, hover, completion, diagnostics" >&2
    exit 1
  fi
  echo "=== Running tests matching: $1 ==="
  "$BIN" test.lua "--name=$1" 2>&1
}

do_check() {
  ensure_built
  if [[ $# -lt 1 ]]; then
    echo "Usage: smoke.sh check <file-or-dir>" >&2
    exit 1
  fi
  echo "=== Checking: $1 ==="
  "$BIN" --check "$1" 2>&1
}

do_lsp_init() {
  ensure_built
  local uri="${1:-file:///D:/workspace/LuaTyping/tlua}"
  local body="{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",\"params\":{\"processId\":null,\"capabilities\":{},\"rootUri\":\"$uri\",\"initializationOptions\":{}}}"

  echo "=== LSP Initialize (rootUri=$uri) ==="
  {
    lsp_request "$body"
    sleep 3
  } | timeout 6 "$BIN" 2>/dev/null | tr -d '\r' | grep -o '{.*}' | while IFS= read -r line; do
    echo "$line"
  done
}

do_lsp_diag() {
  ensure_built
  if [[ $# -lt 1 ]]; then
    echo "Usage: smoke.sh lsp-diag <file.lua>" >&2
    exit 1
  fi
  local filepath="$1"
  local abs_path
  abs_path="$(cd "$(dirname "$filepath")" && pwd)/$(basename "$filepath")"
  local file_uri="file:///${abs_path//\//}"
  local content
  content=$(cat "$filepath" | sed 's/\/\\/g; s/"/\\"/g; s/\t/\t/g' | tr '\n' '\n' | sed ':a;N;$!ba;s/\n/\n/g')

  local init_body="{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",\"params\":{\"processId\":null,\"capabilities\":{\"textDocument\":{\"publishDiagnostics\":{\"relatedInformation\":true}}},\"rootUri\":\"file:///D:/workspace/LuaTyping/tlua\",\"initializationOptions\":{}}}"
  local initialized_body="{\"jsonrpc\":\"2.0\",\"method\":\"initialized\",\"params\":{}}"
  local open_body="{\"jsonrpc\":\"2.0\",\"method\":\"textDocument/didOpen\",\"params\":{\"textDocument\":{\"uri\":\"$file_uri\",\"languageId\":\"lua\",\"version\":1,\"text\":\"$content\"}}}"

  echo "=== LSP Diagnostics for: $filepath ==="
  {
    lsp_request "$init_body"
    sleep 1
    lsp_request "$initialized_body"
    sleep 1
    lsp_request "$open_body"
    sleep 5
  } | timeout 10 "$BIN" 2>/dev/null | tr -d '\r' | grep -o '{.*}' | grep -i "diagnostic" | head -5
}

do_serve() {
  ensure_built
  echo "Starting lua-language-server in LSP mode (stdin/stdout)..."
  echo "Send JSON-RPC messages via stdin. Ctrl+C to stop."
  exec "$BIN"
}

do_version() {
  ensure_built
  "$BIN" --version
}

do_clean() {
  echo "Removing build artifacts..."
  rm -rf build bin
  echo "Done."
}

# ----------------------------------------------------------------
# Main dispatch
# ----------------------------------------------------------------
cmd="${1:-all}"
shift || true

case "$cmd" in
  build)          do_build ;;
  build-luamake)  do_build_luamake ;;
  test)           do_test ;;
  test-name)      do_test_name "$@" ;;
  check)          do_check "$@" ;;
  lsp-init)       do_lsp_init "$@" ;;
  lsp-diag)       do_lsp_diag "$@" ;;
  serve)          do_serve ;;
  version)        do_version ;;
  clean)          do_clean ;;
  all)
    do_build
    echo ""
    do_test
    ;;
  *)
    echo "Unknown command: $cmd" >&2
    echo "Run 'smoke.sh' with no args for build+test." >&2
    exit 1
    ;;
esac
