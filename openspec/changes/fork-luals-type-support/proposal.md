## Why

TypingLua 定义了一套在 Lua 语法上添加类型注解的语法（如 `local x: number`、`function f(a: string): boolean`），目前只能通过命令行工具 `tluac`/`tlua` 进行离线转译和运行。开发者在 VSCode 中编辑 `.tlua` 文件时缺乏实时语言感知：没有语法高亮、没有自动补全、没有跳转定义。先前评估的"透明转译代理"方案（在 VSCode 扩展层将 `.tlua` 空格填充后喂给 LuaLS）虽然不修改 LuaLS，但引入了额外的转译层、影子文件管理和诊断合并等复杂度，且在类型位置无法提供任何智能功能。直接 fork LuaLS（lua-language-server）并修改其 Lua 编写的递归下降解析器来原生理解 TypingLua 语法，可以一步到位获得 LuaLS 的全部能力（补全、Hover、Go-to-definition、诊断等），同时为将来的类型检查奠定基础。LuaLS 核心逻辑用 Lua 编写，可扩展性强；其解析器为手写递归下降，结构清晰，适合注入类型注解支持。

## What Changes

- **Fork LuaLS 源码**：在 `F:\MiscProjects\lua-language-server` 维护一份 LuaLS 的 fork 版本，作为 TypingLua 的 LSP 后端。
- **修改 LuaLS 解析器（`script/parser/compile.lua`）**：在解析器的关键位置注入类型注解识别逻辑——新增 `skipTypeAnnotation()` 和 `skipTypeExpression()` 函数，在 `parseLocal`、`parseParams`、`parseFunction`、`parseVarTails` 等函数中检测 `:` token 并跳过后续的类型表达式（Type Erasure），使带类型注解的代码对 LuaLS 类型引擎表现为合法 Lua。
- **新增 VSCode 扩展（`vscode-tlua`）**：提供 `.tlua` 文件关联和 TextMate 语法高亮（含类型注解 scope），内嵌 fork 版 LuaLS 作为语言服务器后端。
- **保留现有 C 工具链**：`tluac`/`tlua` 离线工具链不变，fork LuaLS 仅用于编辑器内的实时语言服务。

## Capabilities

### New Capabilities
- `luals-parser-mod`: LuaLS 解析器修改——在 `script/parser/compile.lua` 中注入类型注解的 Type Erasure 逻辑，使解析器能跳过 `:` 后的类型表达式而不报错，覆盖 local 变量、函数参数、函数返回类型等所有注入点。
- `vscode-extension`: VSCode 扩展——`.tlua` 文件关联、TextMate 语法高亮（Lua 基础 + 类型注解 scope）、内嵌 fork LuaLS 作为 LSP 后端。

### Modified Capabilities
- `tlua-transpile`: 保持现有转译功能不变，但 `--lsp-erase` 空格填充模式不再需要（由 fork LuaLS 直接处理），此 capability 的 requirements 无实质修改。

## Impact

- **新增外部仓库依赖**：`F:\MiscProjects\lua-language-server`（LuaLS fork），需要持续跟踪上游更新并 rebase。
- **修改源文件**：主要修改 `lua-language-server/script/parser/compile.lua`（约 4000+ 行的解析器核心文件）。
- **新增目录**：`vscode-tlua/`（VSCode 扩展项目，含 `package.json`、`syntaxes/`、`src/`）。
- **VSCode 扩展依赖**：`vscode-languageclient` npm 包，fork 版 LuaLS 二进制。
- **TypingLua 主项目（C 端）**：无修改，现有 `tluac`/`tlua` 工具链和测试不受影响。
- **长期维护风险**：fork 需要定期与上游 LuaLS 同步，解析器修改需兼顾上游变更。
