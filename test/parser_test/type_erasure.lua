--- TypingLua: Type Erasure Test Suite
--- Tests that inline type annotations are silently consumed
--- without producing any parse errors.

local parser = require 'parser'

local Version = 'Lua 5.4'

local passed = 0
local failed = 0

--- Run a parse test. The script must parse with ZERO errors.
---@param label string  -- human-readable test name
---@param script string -- source code to parse
local function OK(label, script)
    local ast = parser.compile(script, 'Lua', Version)
    if not ast then
        failed = failed + 1
        print(('  FAIL [%s]: ast is nil'):format(label))
        return
    end
    local errs = ast.errs
    if #errs == 0 then
        passed = passed + 1
    else
        failed = failed + 1
        print(('  FAIL [%s]: %d error(s)'):format(label, #errs))
        for i, err in ipairs(errs) do
            print(('    [%d] %s  (start=%s, finish=%s)'):format(
                i, err.type, tostring(err.start), tostring(err.finish)))
        end
    end
end

print('=== TypingLua Type Erasure Tests ===')

---------------------------------------------------------------------
-- 1. Local variable annotations
---------------------------------------------------------------------
OK('local simple type',
[[local x: number = 1]])

OK('local string type',
[[local name: string = "hello"]])

OK('local boolean type',
[[local flag: boolean]])

OK('local no init',
[[local x: number]])

OK('local multiple vars typed',
[[local a: number, b: string, c: boolean = 1, "hi", true]])

OK('local first typed only',
[[local a: number, b, c = 1, 2, 3]])

OK('local mixed typed',
[[local a: number, b: string = 1, "hi"]])

OK('local with const attr',
[[local x: number <const> = 42]])

OK('local with close attr',
[[local x: number <close> = io.open("f")]])

OK('local union type',
[[local x: number | string = 1]])

OK('local nullable type',
[[local x: number? = nil]])

OK('local array type',
[[local x: number[] = {}]])

OK('local generic type',
[[local x: table<string, number> = {}]])

OK('local nested generic',
[[local x: map<string, list<number>> = {}]])

OK('local complex union',
[[local x: string | number | boolean = "hi"]])

OK('local fun type',
[[local f: fun(x: number): string]])

OK('local fun no return',
[[local f: fun(a: number, b: string)]])

OK('local parenthesized type',
[[local x: (number | string) = 1]])

---------------------------------------------------------------------
-- 2. Function parameter annotations
---------------------------------------------------------------------
OK('function param typed',
[[function f(x: number)
end]])

OK('function multi params typed',
[[function f(x: number, y: string, z: boolean)
end]])

OK('function some params typed',
[[function f(x: number, y, z: boolean)
end]])

OK('function param union type',
[[function f(x: number | string)
end]])

OK('function param nullable',
[[function f(x: number?)
end]])

OK('function param array type',
[[function f(items: string[])
end]])

OK('function param generic',
[[function f(t: table<string, number>)
end]])

OK('function param fun type',
[[function f(cb: fun(x: number): boolean)
end]])

OK('function varargs still work',
[[function f(x: number, ...)
end]])

---------------------------------------------------------------------
-- 3. Function return type annotations
---------------------------------------------------------------------
OK('function return type simple',
[[function f(): number
    return 1
end]])

OK('function return type string',
[[function f(): string
    return "hello"
end]])

OK('function return multi types',
[[function f(): number, string
    return 1, "hi"
end]])

OK('function return parenthesized',
[[function f(): (number, string)
    return 1, "hi"
end]])

OK('function return union',
[[function f(): number | string
    return 1
end]])

OK('function return nullable',
[[function f(): number?
    return nil
end]])

OK('function return array',
[[function f(): number[]
    return {}
end]])

OK('function return generic',
[[function f(): table<string, number>
    return {}
end]])

OK('function params and return',
[[function f(x: number, y: string): boolean
    return true
end]])

OK('function complex',
[[function f(a: number | string, b: boolean?): table<string, any>
    return {}
end]])

---------------------------------------------------------------------
-- 4. Local function with types
---------------------------------------------------------------------
OK('local function typed',
[[local function f(x: number): string
    return tostring(x)
end]])

OK('local function no return type',
[[local function f(x: number, y: string)
    print(x, y)
end]])

OK('local function multi return',
[[local function f(): number, string
    return 1, "hi"
end]])

---------------------------------------------------------------------
-- 5. Method definitions (colon syntax)
---------------------------------------------------------------------
OK('method with types',
[[function obj:method(x: number): string
    return tostring(x)
end]])

OK('method params only',
[[function obj:method(a: number, b: string)
end]])

---------------------------------------------------------------------
-- 6. Assignment with type (parseVarTails / parseMultiVars)
---------------------------------------------------------------------
-- Note: assignments to existing variables don't normally have type annotations
-- in our design, but locals declared in parseLocal's multi-var path do.
OK('local multi with parseMultiVars',
[[local x: number, y: string, z: boolean = 1, "a", true]])

---------------------------------------------------------------------
-- 7. Standard Lua still works (regression tests)
---------------------------------------------------------------------
OK('plain local',
[[local x = 1]])

OK('plain local multi',
[[local a, b, c = 1, 2, 3]])

OK('plain function',
[[function f(x, y)
    return x + y
end]])

OK('plain local function',
[[local function f(x, y)
    return x + y
end]])

OK('for loop',
[[for i = 1, 10 do
    print(i)
end]])

OK('for in loop',
[[for k, v in pairs(t) do
    print(k, v)
end]])

OK('while loop',
[[while true do
    break
end]])

OK('repeat until',
[[repeat
    x = x + 1
until x > 10]])

OK('if elseif else',
[[if x > 0 then
    print("pos")
elseif x < 0 then
    print("neg")
else
    print("zero")
end]])

OK('table constructor',
[[local t = {
    a = 1,
    b = "hi",
    [3] = true,
}]])

OK('method call',
[[obj:method(1, 2, 3)]])

OK('chained calls',
[[f(1)(2)(3)]])

OK('string call',
[[print "hello"]])

OK('do block',
[[do
    local x = 1
end]])

OK('nested functions',
[[function outer()
    local function inner()
        return 1
    end
    return inner()
end]])

OK('return with comma (not a type)',
[[function f()
    return 1, 2, 3
end]])

---------------------------------------------------------------------
-- 8. Edge cases and combinations
---------------------------------------------------------------------
OK('typed local then assignment',
[[local x: number = 1
x = 2]])

OK('typed in do block',
[[do
    local x: number = 1
    local y: string = "hi"
end]])

OK('typed in if block',
[[if true then
    local x: number = 1
end]])

OK('typed in for body',
[[for i = 1, 10 do
    local s: string = tostring(i)
end]])

OK('typed in while body',
[[while true do
    local n: number = 0
    break
end]])

OK('function returns then statement',
[[function f(): number
    return 1
end
local x = f()]])

OK('multiple functions with types',
[[function f(x: number): string
    return tostring(x)
end
function g(s: string): number
    return tonumber(s)
end]])

OK('nested typed functions',
[[function outer(x: number): fun(y: string): boolean
    return function(y: string): boolean
        return true
    end
end]])

OK('complex real-world example',
[[local function map(list: table, fn: fun(item: any): any): table
    local result: table = {}
    for i = 1, #list do
        result[i] = fn(list[i])
    end
    return result
end]])

OK('empty function body with types',
[[function f(x: number): number
end]])

OK('immediately invoked function with types',
[[(function(x: number): number
    return x
end)(42)]])

---------------------------------------------------------------------
-- Summary
---------------------------------------------------------------------
print(('=== Results: %d passed, %d failed ==='):format(passed, failed))
if failed > 0 then
    error(('Type erasure tests: %d failure(s)'):format(failed))
end
