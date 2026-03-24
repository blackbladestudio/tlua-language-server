-- Test TypingLua preprocessor

local function preprocessTypingLua(lua)
    -- Convert local name: type = value -> ---@type type\nlocal name = value
    lua = lua:gsub('local%s+([%w_]+)%s*:%s*([^=]+)%s*=', function(name, typeExpr)
        return '---@type ' .. typeExpr:match('^%s*(.-)%s*$') .. '\nlocal ' .. name .. ' ='
    end)
    
    -- Convert function with parameters and return type
    lua = lua:gsub('function%s+([%w_.]+)%s*%(([^)]*)%)%s*:%s*([^\r\n]+)', function(funcName, params, returnType)
        local cleanParams = {}
        local paramDocs = {}
        
        -- Parse parameters
        if params and params ~= '' then
            for rawParam in params:gmatch('[^,]+') do
                local param = rawParam:match('^%s*(.-)%s*$') -- trim
                if param:match(':') then
                    local name, typeExpr = param:match('([%w_]+)%s*:%s*(.+)')
                    if name and typeExpr then
                        table.insert(cleanParams, name)
                        table.insert(paramDocs, '---@param ' .. name .. ' ' .. typeExpr:match('^%s*(.-)%s*$'))
                    end
                else
                    table.insert(cleanParams, param)
                end
            end
        end
        
        -- Add return type annotation
        local returnDoc = '---@return ' .. returnType:match('^%s*(.-)%s*$')
        
        -- Build documentation
        local docs = {}
        for _, paramDoc in ipairs(paramDocs) do
            table.insert(docs, paramDoc)
        end
        table.insert(docs, returnDoc)
        
        local docString = table.concat(docs, '\n') .. '\n'
        return docString .. 'function ' .. funcName .. '(' .. table.concat(cleanParams, ', ') .. ')'
    end)
    
    -- Convert function parameters only (no return type): name: type -> name (and add @param)
    lua = lua:gsub('function%s+([%w_.]+)%s*%(([^)]*)%)', function(funcName, params)
        -- Skip if this was already handled by the return-type pattern above
        if params:match(':') then
            local cleanParams = {}
            local paramDocs = {}
            
            for rawParam in params:gmatch('[^,]+') do
                local param = rawParam:match('^%s*(.-)%s*$') -- trim
                if param:match(':') then
                    local name, typeExpr = param:match('([%w_]+)%s*:%s*(.+)')
                    if name and typeExpr then
                        table.insert(cleanParams, name)
                        table.insert(paramDocs, '---@param ' .. name .. ' ' .. typeExpr:match('^%s*(.-)%s*$'))
                    end
                else
                    table.insert(cleanParams, param)
                end
            end
            
            local docString = ''
            if #paramDocs > 0 then
                docString = table.concat(paramDocs, '\n') .. '\n'
            end
            
            return docString .. 'function ' .. funcName .. '(' .. table.concat(cleanParams, ', ') .. ')'
        end
    end)
    
    return lua
end

-- Test input
local input = [[
-- Simple test
local name: string = "test"
local age: number = 42

function greet(user: string, count: number): string
    return "Hello " .. user .. " x" .. tostring(count)
end

function processUser(name: string, age: number): {name: string, age: number, valid: boolean}
    return {
        name = name,
        age = age,
        valid = age >= 18
    }
end

local greeting = greet("Bob", 3)
local result = processUser("Bob", 25)
]]

print("=== INPUT ===")
print(input)
print("\n=== OUTPUT ===")
print(preprocessTypingLua(input))