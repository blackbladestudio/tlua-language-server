/**
 * Convert TypingLua syntax to LuaLS annotations
 */
export function convertTypingLuaToLuaLS(content: string): string {
    // Convert local variable type annotations: local name: type = value
    content = content.replace(/local\s+(\w+)\s*:\s*([^=]+?)\s*=/g, (match, varName, typeExpr) => {
        // Clean up and normalize type expression
        typeExpr = typeExpr.trim();
        // Convert union types: remove spaces around |
        typeExpr = typeExpr.replace(/\s*\|\s*/g, '|');
        
        return `---@type ${typeExpr}\nlocal ${varName} =`;
    });
    
    // Convert function definitions with parameters and return types
    // Pattern: function name(param: type, ...): returnType
    content = content.replace(/function\s+(\w+)\s*\(([^)]*)\)\s*:\s*([^\n\r{]+)/g, (match, funcName, params, returnType) => {
        returnType = returnType.trim().replace(/\s*\|\s*/g, '|');
        
        const annotations: string[] = [];
        const cleanParams: string[] = [];
        
        if (params.trim()) {
            // Split parameters by comma and process each
            const paramList = params.split(',');
            for (const param of paramList) {
                const trimmedParam = param.trim();
                const typeMatch = trimmedParam.match(/(\w+)\s*:\s*(.+)/);
                
                if (typeMatch) {
                    const [, paramName, paramType] = typeMatch;
                    const cleanType = paramType.trim().replace(/\s*\|\s*/g, '|');
                    annotations.push(`---@param ${paramName} ${cleanType}`);
                    cleanParams.push(paramName);
                } else {
                    cleanParams.push(trimmedParam);
                }
            }
        }
        
        annotations.push(`---@return ${returnType}`);
        
        const result = annotations.join('\n') + `\nfunction ${funcName}(${cleanParams.join(', ')})`;
        return result;
    });
    
    // Convert function definitions with only parameters (no return type)
    // Pattern: function name(param: type, ...)
    content = content.replace(/function\s+(\w+)\s*\(([^)]*)\)(?!\s*:)/g, (match, funcName, params) => {
        if (!params.trim() || !params.includes(':')) {
            return match; // No type annotations, leave as is
        }
        
        const annotations: string[] = [];
        const cleanParams: string[] = [];
        
        const paramList = params.split(',');
        for (const param of paramList) {
            const trimmedParam = param.trim();
            const typeMatch = trimmedParam.match(/(\w+)\s*:\s*(.+)/);
            
            if (typeMatch) {
                const [, paramName, paramType] = typeMatch;
                const cleanType = paramType.trim().replace(/\s*\|\s*/g, '|');
                annotations.push(`---@param ${paramName} ${cleanType}`);
                cleanParams.push(paramName);
            } else {
                cleanParams.push(trimmedParam);
            }
        }
        
        const result = annotations.join('\n') + `\nfunction ${funcName}(${cleanParams.join(', ')})`;
        return result;
    });
    
    return content;
}