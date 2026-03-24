## 1. Parser Core: Type Expression Skipping Functions

- [x] 1.1 Implement `skipTypeAtom()` in `compile.lua` — consume a single type atom: word identifier, `fun(...)` function signature, `table<K,V>` generic, or `(type-expr)` parenthesized group
- [x] 1.2 Implement `skipTypeExpression()` in `compile.lua` — consume a full type expression: call `skipTypeAtom()`, then handle postfix `[]` and `?`, then handle union `|` recursively
- [x] 1.3 Implement `skipTypeAnnotation()` in `compile.lua` — detect `:` token and if present consume it + call `skipTypeExpression()`; return false if no `:`
- [x] 1.4 Add forward declarations for `skipTypeAtom`, `skipTypeExpression`, `skipTypeAnnotation` near the top of `compile.lua` alongside existing forward declarations

## 2. Parser Injection: Local Variable Type Annotations

- [x] 2.1 Modify `parseLocal()` — insert `skipSpace()` + `skipTypeAnnotation()` after `parseName(true)` and before `createLocal(name, parseLocalAttrs())`
- [x] 2.2 Modify `parseVarTails()` — insert `skipSpace()` + `skipTypeAnnotation()` after each `parser(true)` call (for 2nd variable, 3rd variable, and rest-loop variable) and before `createLocal()`

## 3. Parser Injection: Function Parameter Type Annotations

- [x] 3.1 Modify `parseParams()` — in the `CharMapWord` branch, insert `skipSpace()` + `skipTypeAnnotation()` after `Index = Index + 2` (parameter name consumed) and before `goto CONTINUE`

## 4. Parser Injection: Function Return Type Annotations

- [x] 4.1 Modify `parseFunction()` — after `)` closing paren is consumed and `skipSpace(true)`, insert return type erasure block: detect `:`, consume first return type, then loop with lookahead comma disambiguation for multi-return types
- [x] 4.2 Handle parenthesized return types `(): (number, string)` — when `:` is followed by `(`, consume matching `)` as a type group

## 5. Testing: Parser Modifications

- [x] 5.1 Create test file `test_type_erasure.lua` with test cases for: local with type, local with type + initializer, local with union type, local with array type, local with optional type, local with table generic type, local with function signature type
- [x] 5.2 Add test cases for multiple locals with types: `local a: string, b: number = "hi", 1`
- [x] 5.3 Add test cases for local with type + `<const>` attribute: `local x: number <const> = 1`
- [x] 5.4 Add test cases for function parameter types: single, multiple, mixed typed/untyped, complex types
- [x] 5.5 Add test cases for function return types: single, multiple, parenthesized, with parameters
- [x] 5.6 Add test cases for method definition with return type: `function MyClass:init(name: string): void`
- [x] 5.7 Add backward compatibility test cases: pure Lua code, method calls, bitwise OR, Lua 5.4 attributes — verify AST identical to stock LuaLS
- [x] 5.8 Add edge case tests: nested `fun()` in type position, `fun(cb: fun(x: number): void): string`, deeply nested generics

## 6. VSCode Extension: Project Setup

- [x] 6.1 Initialize `vscode-tlua/` directory with `package.json` (extension manifest): extension ID `typinglua.vscode-tlua`, language contribution for `tlua`, activation event `onLanguage:tlua`
- [x] 6.2 Create `vscode-tlua/tsconfig.json` and basic TypeScript build configuration
- [x] 6.3 Add `vscode-languageclient` dependency to `package.json`

## 7. VSCode Extension: TextMate Grammar

- [x] 7.1 Create `vscode-tlua/syntaxes/tlua.tmLanguage.json` — base Lua grammar with injected type annotation scopes
- [x] 7.2 Add type annotation patterns: colon + type name, union operator `|`, optional `?`, array `[]`, generic angle brackets `<>`, `fun` keyword in type context
- [x] 7.3 Register grammar in `package.json` under `contributes.grammars`

## 8. VSCode Extension: LSP Client

- [x] 8.1 Create `vscode-tlua/src/extension.ts` — implement `activate()` and `deactivate()` functions
- [x] 8.2 Implement LSP client: spawn fork LuaLS process, configure `documentSelector` for `tlua` language ID
- [x] 8.3 Add configuration option `typinglua.serverPath` for custom LuaLS binary path with default fallback to bundled binary
- [x] 8.4 Add error handling: display error notification if LuaLS binary not found

## 9. Integration Testing

- [x] 9.1 Manual integration test: open a `.tlua` file with type annotations in VSCode, verify no syntax errors displayed
- [x] 9.2 Manual integration test: verify completion works after typed local declaration
- [x] 9.3 Manual integration test: verify hover works on variables declared with type annotations
- [x] 9.4 Manual integration test: verify go-to-definition works across `.tlua` files
- [x] 9.5 Manual integration test: verify `.lua` files are not affected when TypingLua extension is installed alongside official Lua extension
