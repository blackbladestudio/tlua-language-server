import * as path from 'path';
import * as fs from 'fs';
import * as vscode from 'vscode';
import {
    LanguageClient,
    LanguageClientOptions,
    ServerOptions,
    DidOpenTextDocumentNotification,
    DidChangeTextDocumentNotification,
    TextDocumentSyncKind,
} from 'vscode-languageclient/node';
import { convertTypingLuaToLuaLS } from './typeConverter';

let client: LanguageClient | undefined;

/**
 * Resolve the path to the fork LuaLS binary.
 * Priority:
 *   1. User-configured `typinglua.serverPath`
 *   2. Bundled binary at `<extension>/server/bin/lua-language-server`
 */
function resolveServerPath(context: vscode.ExtensionContext): string | undefined {
    // 1. Check user config
    const config = vscode.workspace.getConfiguration('typinglua');
    const configuredPath = config.get<string>('serverPath');
    if (configuredPath && configuredPath.trim() !== '') {
        const resolved = configuredPath.trim();
        if (fs.existsSync(resolved)) {
            return resolved;
        }
        vscode.window.showErrorMessage(
            `TypingLua: Configured server path not found: ${resolved}`
        );
        return undefined;
    }

    // 2. Bundled binary
    const ext = process.platform === 'win32' ? '.exe' : '';
    const bundledPath = path.join(
        context.extensionPath,
        'server',
        'bin',
        `lua-language-server${ext}`
    );
    if (fs.existsSync(bundledPath)) {
        return bundledPath;
    }

    // 3. Fallback: try to find lua-language-server in the parent directory
    //    (development convenience — vscode-tlua lives inside lua-language-server repo)
    const devPath = path.resolve(
        context.extensionPath,
        '..',
        'bin',
        `lua-language-server${ext}`
    );
    if (fs.existsSync(devPath)) {
        return devPath;
    }

    vscode.window.showErrorMessage(
        'TypingLua: Language server binary not found. ' +
        'Please set "typinglua.serverPath" in settings or place the server under <extension>/server/.'
    );
    return undefined;
}

export function activate(context: vscode.ExtensionContext): void {
    console.log('TypingLua: Extension activating...');
    console.log('  Extension path:', context.extensionPath);
    
    const serverPath = resolveServerPath(context);
    if (!serverPath) {
        console.error('TypingLua: No server path found');
        return;
    }

    // For development mode when server is in ../bin/lua-language-server.exe
    // we need to go up one level to find main.lua
    const binDir = path.dirname(serverPath);
    const serverDir = path.dirname(binDir); // Go up from bin/ to root
    const mainLua = path.join(serverDir, 'main.lua');

    // Validate main.lua exists
    if (!fs.existsSync(mainLua)) {
        const errorMsg = `TypingLua: main.lua not found at: ${mainLua}`;
        console.error(errorMsg);
        vscode.window.showErrorMessage(errorMsg);
        return;
    }

    console.log('TypingLua: Starting server...');
    console.log('  Server path:', serverPath);
    console.log('  Server dir:', serverDir);
    console.log('  Main.lua:', mainLua);
    console.log('  Working directory:', serverDir);

    const serverOptions: ServerOptions = {
        command: serverPath,
        args: [mainLua],
        options: {
            cwd: serverDir,
        },
    };

    const clientOptions: LanguageClientOptions = {
        documentSelector: [
            { scheme: 'file', language: 'tlua' },
        ],
        synchronize: {
            fileEvents: vscode.workspace.createFileSystemWatcher('**/*.tlua'),
        },
        outputChannelName: 'TypingLua Language Server',
        revealOutputChannelOn: 4, // Show output on error
        middleware: {
            didOpen: async (document, next) => {
                console.log('TypingLua: Middleware - Document opened, converting...');
                // Convert TypingLua syntax to LuaLS annotations
                const originalContent = document.getText();
                const convertedContent = convertTypingLuaToLuaLS(originalContent);
                
                console.log('TypingLua: Original length:', originalContent.length);
                console.log('TypingLua: Converted length:', convertedContent.length);
                
                // For now, just pass through - middleware approach is complex
                // We'll implement conversion in the server instead
                await next(document);
            }
        },
        errorHandler: {
            error: (error, message, count) => {
                console.error('TypingLua: LSP Error:', error, message, count);
                return { action: 1 }; // Continue
            },
            closed: () => {
                console.error('TypingLua: Connection closed');
                return { action: 1 }; // Don't restart
            }
        }
    };

    client = new LanguageClient(
        'typinglua',
        'TypingLua Language Server',
        serverOptions,
        clientOptions
    );

    console.log('TypingLua: Created language client');

    // Add detailed error handling
    client.onDidChangeState((event) => {
        console.log('TypingLua: Client state changed:', event);
        const state = event.newState;
        if (state === 1) { // Starting
            console.log('TypingLua: Client starting...');
        } else if (state === 2) { // Running
            console.log('TypingLua: Client running!');
            vscode.window.showInformationMessage('TypingLua: Language server started successfully');
        } else if (state === 3) { // Stopped
            console.log('TypingLua: Client stopped');
        }
    });


    // Start the client
    client.start().then(() => {
        console.log('TypingLua: Client started successfully');
    }).catch((error: any) => {
        console.error('TypingLua: Failed to start client:', error);
        vscode.window.showErrorMessage(`TypingLua: Failed to start: ${error.message || error}`);
    });
    
    console.log('TypingLua: Starting client...');
    
    context.subscriptions.push({
        dispose: () => {
            console.log('TypingLua: Disposing client');
            if (client) {
                client.stop();
            }
        },
    });

    console.log('TypingLua extension activated successfully');
}

export function deactivate(): Thenable<void> | undefined {
    if (!client) {
        return undefined;
    }
    return client.stop();
}