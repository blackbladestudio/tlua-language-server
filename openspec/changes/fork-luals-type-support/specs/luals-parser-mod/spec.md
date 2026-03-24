## ADDED Requirements

### Requirement: skipTypeAnnotation function
The modified LuaLS parser SHALL include a `skipTypeAnnotation()` function that detects a `:` token at the current parser position, and if present, consumes it along with the subsequent type expression by advancing the token `Index`. If no `:` token is present, the function SHALL return without consuming any tokens.

#### Scenario: Colon followed by type expression
- **WHEN** the parser encounters `Index` pointing to a `:` token followed by a valid type expression
- **THEN** `skipTypeAnnotation()` SHALL consume the `:` and the entire type expression, advancing `Index` past them

#### Scenario: No colon present
- **WHEN** the parser encounters `Index` pointing to a token that is not `:`
- **THEN** `skipTypeAnnotation()` SHALL not modify `Index` and SHALL return false

### Requirement: skipTypeExpression function
The parser SHALL include a `skipTypeExpression()` function that consumes a complete TypingLua type expression from the current token position. It SHALL handle all type expression forms defined in the `tlua-syntax` spec: base type names, union types (`|`), optional types (`?`), array types (`[]`), table generic types (`table<K,V>`), function signature types (`fun(...): R`), and parenthesized type groups (`(T1, T2)`).

#### Scenario: Simple base type
- **WHEN** `skipTypeExpression()` encounters the token `number`
- **THEN** it SHALL consume one word token and advance `Index` by 2

#### Scenario: Union type
- **WHEN** `skipTypeExpression()` encounters tokens `number | string`
- **THEN** it SHALL consume `number`, `|`, and `string`, advancing `Index` past all three

#### Scenario: Optional type
- **WHEN** `skipTypeExpression()` encounters tokens `string ?`
- **THEN** it SHALL consume `string` and `?`

#### Scenario: Array type
- **WHEN** `skipTypeExpression()` encounters tokens `number [ ]`
- **THEN** it SHALL consume `number`, `[`, and `]`

#### Scenario: Nested array type
- **WHEN** `skipTypeExpression()` encounters tokens `number [ ] [ ]`
- **THEN** it SHALL consume `number`, `[`, `]`, `[`, `]`

#### Scenario: Table generic type
- **WHEN** `skipTypeExpression()` encounters tokens `table < string , number >`
- **THEN** it SHALL consume all tokens from `table` through the matching `>`

#### Scenario: Function signature type
- **WHEN** `skipTypeExpression()` encounters tokens `fun ( x : number ) : string`
- **THEN** it SHALL consume all tokens from `fun` through `string`

#### Scenario: Parenthesized type group
- **WHEN** `skipTypeExpression()` encounters tokens `( number , string )`
- **THEN** it SHALL consume all tokens from `(` through `)`

#### Scenario: Complex combined type
- **WHEN** `skipTypeExpression()` encounters tokens `fun ( a : number ) : string [ ] | nil`
- **THEN** it SHALL consume the entire expression including the union with `nil`

#### Scenario: Termination at assignment
- **WHEN** `skipTypeExpression()` encounters `number` followed by `=`
- **THEN** it SHALL consume only `number` and stop before `=`

#### Scenario: Termination at comma (non-return context)
- **WHEN** `skipTypeExpression()` encounters `number` followed by `,` (in a local declaration or parameter context)
- **THEN** it SHALL consume only `number` and stop before `,`

### Requirement: Local variable type annotation erasure
The parser SHALL skip type annotations on local variable declarations. When parsing `local <name>: <type-expr>`, the parser SHALL consume the `: <type-expr>` portion without creating any AST nodes for it, producing the same AST as if the source were `local <name>`.

#### Scenario: Local with type and initializer
- **WHEN** the parser encounters `local x: number = 42`
- **THEN** the AST SHALL contain a local declaration for `x` with value `42`, and no type annotation node

#### Scenario: Local with type and no initializer
- **WHEN** the parser encounters `local name: string`
- **THEN** the AST SHALL contain a local declaration for `name` with no value, identical to parsing `local name`

#### Scenario: Multiple locals with types
- **WHEN** the parser encounters `local a: string, b: number = "hi", 1`
- **THEN** the AST SHALL contain local declarations for `a` and `b` with values `"hi"` and `1` respectively, with no type nodes

#### Scenario: Local with type and Lua 5.4 attribute
- **WHEN** the parser encounters `local x: number <const> = 1`
- **THEN** the AST SHALL contain a local declaration for `x` with `const` attribute and value `1`, with no type node

#### Scenario: Local with complex union type
- **WHEN** the parser encounters `local x: number | string | nil = 42`
- **THEN** the AST SHALL contain a local declaration for `x` with value `42`, with no type node

#### Scenario: Local without type annotation (backward compatibility)
- **WHEN** the parser encounters `local x = 42`
- **THEN** the AST SHALL be identical to stock LuaLS output (no behavioral change)

### Requirement: Function parameter type annotation erasure
The parser SHALL skip type annotations on function parameters. When parsing a parameter `<name>: <type-expr>` within a function's parameter list, the parser SHALL consume the `: <type-expr>` portion without creating any AST nodes for it.

#### Scenario: Single typed parameter
- **WHEN** the parser encounters `function square(x: number)`
- **THEN** the AST SHALL contain function `square` with parameter `x`, and no type node

#### Scenario: Multiple typed parameters
- **WHEN** the parser encounters `function add(a: number, b: number): number`
- **THEN** the AST SHALL contain function `add` with parameters `a` and `b`, and no type nodes

#### Scenario: Mixed typed and untyped parameters
- **WHEN** the parser encounters `function f(a: number, b, c: string)`
- **THEN** the AST SHALL contain parameters `a`, `b`, `c` — identical to parsing `function f(a, b, c)`

#### Scenario: Anonymous function with typed parameters
- **WHEN** the parser encounters `local g = function(x: number, y: string)`
- **THEN** the AST SHALL contain an anonymous function with parameters `x` and `y`, no type nodes

#### Scenario: Parameter with complex type
- **WHEN** the parser encounters `function f(cb: fun(x: number): string)`
- **THEN** the AST SHALL contain function `f` with parameter `cb`, and the nested `fun(...)` type SHALL be fully consumed

### Requirement: Function return type annotation erasure
The parser SHALL skip return type annotations on function declarations. When parsing `function <name>(<params>): <return-type-list>`, the parser SHALL consume the `: <return-type-list>` portion after the closing `)` without creating any AST nodes.

#### Scenario: Single return type
- **WHEN** the parser encounters `function greet(): string`
- **THEN** the AST SHALL contain function `greet` with no return type node, identical to parsing `function greet()`

#### Scenario: Multiple return types
- **WHEN** the parser encounters `function get_info(): number, string`
- **THEN** the AST SHALL contain function `get_info` with no return type nodes

#### Scenario: Parenthesized multiple return types
- **WHEN** the parser encounters `function get_info(): (number, string)`
- **THEN** the AST SHALL contain function `get_info` with no return type nodes

#### Scenario: Parameters and return type together
- **WHEN** the parser encounters `function add(a: number, b: number): number`
- **THEN** the AST SHALL contain function `add` with parameters `a` and `b`, no type nodes anywhere

#### Scenario: Return type with function body
- **WHEN** the parser encounters `function f(): number\n  return 42\nend`
- **THEN** the AST SHALL contain function `f` with a body containing `return 42`, and no return type node

#### Scenario: No return type (backward compatibility)
- **WHEN** the parser encounters `function f(a, b)`
- **THEN** the AST SHALL be identical to stock LuaLS output

#### Scenario: Method definition with return type
- **WHEN** the parser encounters `function MyClass:init(name: string): void`
- **THEN** the AST SHALL contain a method `init` on `MyClass` with parameter `name` (plus implicit `self`), no type nodes

### Requirement: Multi-return type comma disambiguation
When parsing return type annotations, the parser SHALL correctly disambiguate commas that separate return types from commas that begin the next statement or declaration. A comma followed by a non-keyword identifier SHALL be treated as a return type continuation; a comma followed by a keyword, symbol, or EOF SHALL terminate the return type list.

#### Scenario: Two return types
- **WHEN** the parser encounters `function f(): number, string`
- **THEN** the parser SHALL consume both `number` and `string` as return types

#### Scenario: Return type followed by function body keyword
- **WHEN** the parser encounters `function f(): number\n  local x = 1\nend`
- **THEN** the parser SHALL consume only `number` as the return type and correctly parse `local x = 1` as a statement

#### Scenario: Return type list terminated by end
- **WHEN** the parser encounters `function f(): number, string\nend`
- **THEN** the parser SHALL consume `number, string` as return types and correctly parse `end` as the function close

### Requirement: Standard Lua backward compatibility
All modifications to the parser SHALL preserve 100% backward compatibility with standard Lua 5.4 syntax. Any Lua source file that parses correctly with stock LuaLS SHALL produce an identical AST when parsed with the modified parser.

#### Scenario: Pure Lua file unchanged
- **WHEN** the parser processes a standard Lua 5.4 file containing no type annotations
- **THEN** the AST output SHALL be byte-for-byte identical to stock LuaLS output

#### Scenario: Method call colon not confused with type annotation
- **WHEN** the parser encounters `obj:method(arg)` in standard Lua code
- **THEN** the colon SHALL be parsed as a method call, not a type annotation

#### Scenario: Bitwise OR not confused with union type
- **WHEN** the parser encounters `local x = a | b` in standard Lua code
- **THEN** the `|` SHALL be parsed as a bitwise OR expression, not a union type

#### Scenario: Lua 5.4 attributes still work
- **WHEN** the parser encounters `local x <const> = 42`
- **THEN** the parser SHALL produce the same AST as stock LuaLS, with the `const` attribute intact

### Requirement: No AST pollution
The parser modifications SHALL NOT introduce any new node types, fields, or properties into the LuaLS AST. Type annotations are purely erased at the token level. Downstream LuaLS subsystems (type engine, completion, hover, diagnostics, scope resolution) SHALL receive the same AST structure as they would from standard Lua code.

#### Scenario: AST node types unchanged
- **WHEN** the parser processes `local x: number = 42`
- **THEN** the resulting AST node for `x` SHALL have `type = "local"` with no additional type-related fields

#### Scenario: Completion works after type erasure
- **WHEN** a user triggers completion after `local x: number = ` in a `.tlua` file
- **THEN** LuaLS SHALL provide standard Lua completions (globals, keywords, etc.) without errors
