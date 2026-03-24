-- 复制这个文件并重命名为 test.lua，然后对比功能
-- 这样可以确认问题是否出在类型注解上

local name = "TypingLua" -- 应该有 hover 信息
local age = 25           -- 应该有 hover 信息

function greet(user, times) -- 应该有 hover 信息
    local result = ""
    for i = 1, times do
        result = result .. "Hello " .. user .. "! "
    end
    return result
end

print(greet(name, 3))