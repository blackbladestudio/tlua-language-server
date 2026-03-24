@echo off
echo ======================================
echo TypingLua Fork LuaLS 功能测试
echo ======================================

echo.
echo 1. 测试 LuaLS 版本信息...
bin\lua-language-server.exe --version
if %ERRORLEVEL% neq 0 (
    echo ❌ LuaLS 启动失败
    goto :error
)

echo.
echo 2. 测试类型注解解析...
bin\lua-language-server.exe --check quick_test.tlua
if %ERRORLEVEL% neq 0 (
    echo ❌ 类型注解解析失败
    goto :error
)

echo.
echo 3. 测试标准 Lua 兼容性...
bin\lua-language-server.exe --check standard_lua.lua
if %ERRORLEVEL% neq 0 (
    echo ❌ 标准 Lua 兼容性测试失败
    goto :error
)

echo.
echo 4. 检查 VSCode 扩展...
"C:\Users\%USERNAME%\AppData\Local\Programs\Microsoft VS Code\bin\code.cmd" --list-extensions | findstr tlua >nul
if %ERRORLEVEL% neq 0 (
    echo ❌ VSCode 扩展未安装
    goto :error
)

echo.
echo ✅ 所有基础测试通过！
echo.
echo 手动测试项目：
echo - 在 VSCode 中打开 quick_test.tlua 检查语法高亮
echo - 测试自动补全功能（输入变量名后按 .）
echo - 测试 Hover 功能（鼠标悬停在变量上）
echo - 测试跨文件跳转（在 require 语句上按 F12）
echo.
echo 启动 VSCode 进行手动测试...
start "" "C:\Users\%USERNAME%\AppData\Local\Programs\Microsoft VS Code\Code.exe" quick_test.tlua
goto :end

:error
echo.
echo ❌ 测试失败，请检查上述错误
exit /b 1

:end
echo.
echo 测试完成！