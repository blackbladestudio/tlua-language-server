## Context

TypingLua 在标准 Lua 语法基础上添加了类型注解（`local x: number`、`function f(a: string): boolean` 等）。现有 `tluac`/`tlua` 工具链可离线转译/运行 `.tlua` 文件，但开发者在 VSCode 中编辑时没有语言智能支持。

LuaLS（lua-language-server，sumneko）是最成熟的 Lua LSP 实现，核心逻辑用 Lua 编写，解析器为手写递归下降（`script/parser/compile.lua`，约 4000+ 行）。Token 流存储在一个扁平数组 `Tokens` 中，`Tokens[Index]` 是源码偏移，`Tokens[Index+1]` 是 token 字符串内容，每次消费 `Index = Index + 2`。

我们在 `F:\MiscProjects\lua-language-server` 维护 fork 副本，在 `F:\MiscProjects\TypingLua` 中管理规格和 VSCode 扩展。

### 约束

- 修改必须最小化对上游 LuaLS 代码的侵入，便于长期 rebase。
- Type Erasure 阶段不做类型检查，只"跳过"类型注解使其对 LuaLS 类型引擎透明。
- 标准 Lua 代码行为不得有任何变化（严格超集原则）。

## Goals / Non-Goals

**Goals:**

1. **Type Erasure in Parser**：修改 `compile.lua` 使解析器在遇到 TypingLua 类型注解时静默跳过，不报错、不影响 AST 结构。
2. **覆盖所有注入点**：local 变量（`parseLocal` → `parseMultiVars` → `parseVarTails`）、函数参数（`parseParams`）、函数返回类型（`parseFunction`）、全局变量类型注解。
3. **覆盖所有类型表达式形式**：base types、union（`|`）、optional（`?`）、array（`[]`）、table generic（`table<K,V>`）、function signature（`fun(...):`）。
4. **VSCode 扩展**：提供 `.tlua` 文件关联、基础语法高亮、内嵌 fork LuaLS 作为 LSP 后端。

**Non-Goals:**

- 本阶段不做类型检查或类型推断（纯 erasure）。
- 不修改 LuaLS 的类型引擎、补全引擎、诊断引擎。
- 不在 AST 中存储类型信息节点（类型信息被丢弃，不进入 AST）。
- 不支持高级类型特性（泛型、literal types、mapped types 等）。

## Decisions

### Decision 1: Token-level skipping vs. AST node creation

**选择**：Token-level skipping（纯跳过，不创建 AST 节点）。

**原因**：
- Type Erasure 的目的是让带类型注解的代码对 LuaLS 表现为合法 Lua，不需要类型信息进入 AST。
- 创建 AST 节点会影响下游的 scope resolution、completion、hover 等功能，增加侵入面。
- Token-level skipping 只需要推进 `Index` 指针，对上游代码的修改量最小。

**替代方案**：创建类型 AST 节点并标记为 `ignored` → 侵入面大，与 LuaLS 类型引擎交互复杂，否决。

### Decision 2: skipTypeAnnotation / skipTypeExpression 函数设计

新增两个函数，插入在 `compile.lua` 文件顶部（工具函数区域）：

```lua
-- TypingLua: Skip ': <type-expr>' annotation if present.
-- Returns true if a type annotation was consumed.
local function skipTypeAnnotation()
    if Tokens[Index + 1] ~= ':' then
        return false
    end
    Index = Index + 2   -- consume ':'
    skipSpace()
    skipTypeExpression()
    return true
end

-- TypingLua: Skip a type expression (recursive).
-- Handles: name, name[], name?, T|U, table<K,V>, fun(...): R, (T)
local function skipTypeExpression()
    -- Parse primary type atom
    skipTypeAtom()
    -- Parse postfix: [], ?
    while true do
        skipSpace()
        local tok = Tokens[Index + 1]
        if tok == '[' then
            Index = Index + 2
            skipSpace()
            if Tokens[Index + 1] == ']' then
                Index = Index + 2
            end
        elseif tok == '?' then
            Index = Index + 2
        else
            break
        end
    end
    -- Parse union: |
    skipSpace()
    if Tokens[Index + 1] == '|' then
        Index = Index + 2
        skipSpace()
        skipTypeExpression()  -- recursive for right-hand side
    end
end
```

`skipTypeAtom()` 处理：
- 标识符（word token → `Index = Index + 2`）
- `fun(...)` → 跳过参数列表和可选返回类型
- `table<K,V>` → 识别 `<` 后跳过到匹配的 `>`
- `(type-expr)` → 括号包裹的类型表达式

### Decision 3: 各注入点的修改策略

#### 3a. `parseParams`（Line 2367）— 函数参数类型注解

在参数名解析后（Line 2472 `Index = Index + 2` 之后），插入 `skipTypeAnnotation()` 调用：

```lua
-- 在 CharMapWord 分支中，解析参数名之后：
Index = Index + 2
skipSpace()           -- TypingLua
skipTypeAnnotation()  -- TypingLua: skip ': type'
goto CONTINUE
```

同样，在 `...` 参数后（varargs 的 named vararg 分支之后）也可能需要处理 `...args: type` 的情况（当前 TypingLua 语法不支持，故跳过）。

#### 3b. `parseFunction`（Line 2481）— 函数返回类型

在 `)` 关闭括号解析之后（Line 2580），插入返回类型跳过：

```lua
Index = Index + 2  -- consume ')'
skipSpace(true)
-- TypingLua: skip return type annotation ': type, type'
if Tokens[Index + 1] == ':' then
    Index = Index + 2  -- consume ':'
    skipSpace()
    skipTypeExpression()
    -- Handle multi-return: comma-separated types before function body
    while true do
        skipSpace()
        if Tokens[Index + 1] == ',' then
            -- Lookahead: is next token a type name (not a keyword/action)?
            -- If yes, this is multi-return. If no, it's something else.
            local savedIndex = Index
            Index = Index + 2
            skipSpace()
            local nextTok = Tokens[Index + 1]
            if nextTok and CharMapWord[ssub(nextTok, 1, 1)]
               and not KeyWord[nextTok] then
                skipTypeExpression()
            else
                Index = savedIndex  -- restore, not a return type continuation
                break
            end
        else
            break
        end
    end
    skipSpace(true)
end
```

**关键歧义处理**：多返回类型 `function f(): number, string` 中的逗号 vs. 语句分隔。通过前瞻判断逗号后面是否是 type-name（非关键字标识符），如果是则继续消费返回类型；否则回退。

#### 3c. `parseLocal`（Line 3342）→ `parseVarTails`（Line 3044）— 局部变量类型注解

在 `parseLocal` 中，`parseName` 之后、`createLocal` 之前调用 `skipTypeAnnotation`：

```lua
local name = parseName(true)
if not name then
    missName()
    return nil
end
skipSpace()               -- TypingLua
skipTypeAnnotation()      -- TypingLua: skip ': type'
local loc = createLocal(name, parseLocalAttrs())
```

在 `parseVarTails` 中，每个 `parser(true)` 返回新变量名之后、`createLocal` 之前也需要插入同样的跳过调用。需要注意 Lua 5.4 `<const>`/`<close>` 属性 (`parseLocalAttrs`) 的位置关系：类型注解在属性之前（`local x: number <const> = 1`）。

#### 3d. 全局变量类型注解（赋值语句）

全局变量类型注解形如 `x: number = 42`。在 LuaLS 中，全局赋值通过 `parseAction` → 先解析左侧表达式（`parseExp`），然后检测 `=`。

这里的 `:` 会与方法调用 `obj:method()` 冲突。**区分策略**：
- 在 `parseAction` 中，当左侧是一个简单 name（`getlocal`/`getglobal`），且遇到 `:` 且 `:` 后跟的是 type-name（非 `(`），则视为类型注解并跳过。
- 当 `:` 后跟 word + `(`，则是方法调用，不处理。
- **阶段一可暂缓实现**：全局变量类型注解在实践中较少使用，且歧义处理复杂。优先实现 local 变量和函数相关的注入点。

### Decision 4: 与 Lua 5.4 `<const>`/`<close>` 属性的交互

LuaLS 在 `parseLocalAttrs()` 中处理 `<const>` 和 `<close>` 属性。TypingLua 类型注解应出现在属性之前：

```
local x: number <const> = 1   -- 类型注解在 <const> 之前
```

调用顺序：`parseName` → `skipTypeAnnotation` → `parseLocalAttrs` → `createLocal`。这样 `parseLocalAttrs` 仍然正常工作，类型注解被透明跳过。

### Decision 5: 文件关联策略

**选择**：在 fork LuaLS 中同时支持 `.lua` 和 `.tlua` 文件，通过 VSCode 扩展的 `documentSelector` 配置 `tlua` language ID。

**原因**：
- 让 fork LuaLS 能同时作为普通 Lua 和 TypingLua 的 LSP，减少用户配置负担。
- `.lua` 文件中不会有类型注解（`skipTypeAnnotation` 只在检测到 `:` 时激活），所以无副作用。

### Decision 6: VSCode 扩展架构

- 扩展 ID: `typinglua.vscode-tlua`
- 基于 `vscode-languageclient` 启动 fork LuaLS 进程
- TextMate grammar: 基于 LuaLS 自带的 Lua grammar，添加类型注解相关的 scope（`meta.type.annotation.tlua`、`entity.name.type.tlua`、`keyword.operator.type.union.tlua` 等）
- 扩展仅处理 `tlua` language ID 的文件，不与官方 Lua 扩展冲突

### Decision 7: `skipTypeExpression` 中 `|` 与 Lua 位运算的冲突

在 Lua 5.4 中 `|` 是位或运算符。`skipTypeExpression` 只在 `skipTypeAnnotation` 调用链中执行——即只在检测到 `:` 之后的类型表达式上下文中。此上下文中 `|` 一定是 union 分隔符，不可能是 Lua 表达式，因此不存在歧义。

### Decision 8: `skipTypeExpression` 终止条件

类型表达式的终止由以下 token 触发：
- `=`（赋值）
- `,`（在 local 声明和参数列表中分隔变量/参数）
- `)`（参数列表结束）
- 关键字（`do`, `then`, `end`, `local`, `return` 等，即 `ChunkFinishMap` 或 `ChunkStartMap` 中的 token）
- 换行/EOF

`skipTypeAtom`/`skipTypeExpression` 通过检查当前 token 是否为合法的类型组成部分（标识符、`fun`、`table`、`<`、`[`、`]`、`?`、`|`、`(`、`)`）来决定是否继续消费。遇到不属于类型语法的 token 时自然停止。

## Risks / Trade-offs

### [Risk] 上游 LuaLS 更新导致 merge conflict
→ **Mitigation**: 修改集中在 `compile.lua` 一个文件中，且以函数插入和少量 call-site 注入为主。使用 git rebase 时冲突范围可控。在 fork 中将新增函数放在文件顶部独立区域，减少与上游改动的交叉。

### [Risk] `skipTypeExpression` 消费了过多 token 导致后续解析错误
→ **Mitigation**: 每个 skipType* 函数都有明确的终止条件，不会消费非类型 token。编写详尽的测试用例覆盖边界情况（空类型、嵌套泛型、union chain 等）。

### [Risk] 多返回类型中逗号歧义
→ **Mitigation**: 函数返回类型的逗号通过前瞻判断——如果逗号后是非关键字标识符则为类型继续，否则停止。这在语法上是无歧义的，因为函数体必须以关键字（如 `local`, `return`, `if`, `end`）或表达式语句开始。

### [Risk] 全局变量类型注解与方法调用 `:` 冲突
→ **Mitigation**: 阶段一暂缓全局变量类型注解支持（标记为 Non-Goal），在 local 和 function 场景稳定后再处理。

### [Trade-off] 类型信息完全丢弃
→ 这是有意为之的 trade-off。阶段一目标是"不报错 + 标准 Lua 智能"，不是"类型感知智能"。未来阶段可以将 skipType* 改为 parseType*，构建类型 AST 节点。

### [Trade-off] 需要维护独立的 VSCode 扩展
→ 无法以插件形式扩展官方 LuaLS 扩展。但独立扩展可以完全控制 language ID 和配置，不与其他 Lua 扩展冲突。

## Open Questions

1. **全局变量类型注解的优先级**：是否在阶段一就需要支持 `x: number = 42`？如果暂缓，用户使用全局类型注解时会收到 LuaLS 的语法错误。
2. **类型注解中的括号 `(T1, T2)` 处理**：多返回类型可用括号包裹 `function f(): (number, string)`，这与 Lua 的表达式括号是否有歧义？（答：不会，因为只在 `:` 后的类型上下文中解析括号）
3. **VSCode 扩展是否需要独立的设置页面**：还是直接复用 LuaLS 的设置 namespace？
4. **`fun()` 类型表达式中的嵌套函数签名**：`fun(cb: fun(x: number): void): string` 是否需要在阶段一支持？（语法规范中已定义，应支持）
