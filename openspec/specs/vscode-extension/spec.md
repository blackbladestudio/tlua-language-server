## ADDED Requirements

### Requirement: .tlua file association
The VSCode extension SHALL register the `tlua` language ID and associate it with the `.tlua` file extension. When a user opens a `.tlua` file, VSCode SHALL automatically activate the extension and provide language features.

#### Scenario: Open .tlua file
- **WHEN** a user opens a file with the `.tlua` extension in VSCode
- **THEN** the editor SHALL set the language mode to `tlua` and activate the TypingLua extension

#### Scenario: Language mode displayed
- **WHEN** a `.tlua` file is open and active
- **THEN** the VSCode status bar SHALL display `TypingLua` (or `tlua`) as the language mode

### Requirement: TextMate syntax highlighting
The extension SHALL provide TextMate grammar-based syntax highlighting for `.tlua` files. The grammar SHALL extend a standard Lua grammar to include scopes for type annotation constructs: type names after `:`, union operators (`|`), optional markers (`?`), array brackets (`[]`), generic angle brackets (`<`, `>`), and `fun` keyword in type context.

#### Scenario: Standard Lua highlighting preserved
- **WHEN** a `.tlua` file contains only standard Lua code (no type annotations)
- **THEN** syntax highlighting SHALL be identical to standard Lua highlighting

#### Scenario: Type annotation highlighted
- **WHEN** a `.tlua` file contains `local x: number = 42`
- **THEN** `local` SHALL be highlighted as a keyword, `x` as a variable, `: number` SHALL be highlighted with type-annotation-specific scopes, and `42` as a number literal

#### Scenario: Union type highlighted
- **WHEN** a `.tlua` file contains `local x: number | string`
- **THEN** `number` and `string` SHALL be highlighted as type names, and `|` SHALL be highlighted as a type operator

#### Scenario: Function signature type highlighted
- **WHEN** a `.tlua` file contains `local cb: fun(x: number): string`
- **THEN** `fun` SHALL be highlighted as a type keyword, parameter types and return type SHALL be highlighted with type scopes

### Requirement: LSP client integration
The extension SHALL include an LSP client that launches the fork LuaLS binary as a language server process and communicates with it using the Language Server Protocol. The client SHALL be configured to handle documents with the `tlua` language ID.

#### Scenario: Extension activation starts LSP server
- **WHEN** the extension is activated (e.g., a `.tlua` file is opened)
- **THEN** the extension SHALL spawn the fork LuaLS process and establish an LSP connection

#### Scenario: Completion available
- **WHEN** a user types in a `.tlua` file and triggers auto-completion
- **THEN** the LSP client SHALL forward the completion request to the fork LuaLS server and display the results

#### Scenario: Hover information available
- **WHEN** a user hovers over a variable or function name in a `.tlua` file
- **THEN** the LSP client SHALL display hover information provided by the fork LuaLS server

#### Scenario: Go-to-definition available
- **WHEN** a user invokes "Go to Definition" on a symbol in a `.tlua` file
- **THEN** the LSP client SHALL navigate to the definition location provided by the fork LuaLS server

#### Scenario: Diagnostics displayed
- **WHEN** the fork LuaLS server reports diagnostics for a `.tlua` file
- **THEN** the extension SHALL display those diagnostics as errors, warnings, or information in the editor

### Requirement: No conflict with official Lua extension
The extension SHALL NOT conflict with the official sumneko Lua extension. It SHALL use a distinct language ID (`tlua`) and a distinct extension ID. Users SHALL be able to have both extensions installed simultaneously — the official extension handles `.lua` files and the TypingLua extension handles `.tlua` files.

#### Scenario: Both extensions installed
- **WHEN** a user has both the official Lua extension and the TypingLua extension installed
- **THEN** `.lua` files SHALL be handled by the official extension and `.tlua` files SHALL be handled by the TypingLua extension, with no errors or conflicts

#### Scenario: .lua file not affected
- **WHEN** the TypingLua extension is installed and a `.lua` file is opened
- **THEN** the TypingLua extension SHALL NOT activate for that file or interfere with its language features

### Requirement: Bundled fork LuaLS binary
The extension SHALL bundle or reference the fork LuaLS binary. The extension SHALL provide a configuration option to specify a custom path to the LuaLS binary, with a default that points to the bundled binary.

#### Scenario: Default binary path
- **WHEN** the extension is installed and no custom path is configured
- **THEN** the extension SHALL use the bundled fork LuaLS binary

#### Scenario: Custom binary path
- **WHEN** a user configures a custom LuaLS binary path in VSCode settings
- **THEN** the extension SHALL use the specified binary instead of the bundled one

#### Scenario: Binary not found
- **WHEN** the configured LuaLS binary path does not exist or is not executable
- **THEN** the extension SHALL display an error message to the user
