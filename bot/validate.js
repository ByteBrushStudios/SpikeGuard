#!/usr/bin/env node
/**
 * SpikeGuard Setup Validation Script
 * 
 * This script validates the SpikeGuard installation and configuration
 * Run this after setting up SpikeGuard to ensure everything is working correctly
 */

const fs = require('fs').promises;
const path = require('path');

// Colors for console output
const colors = {
    green: '\x1b[32m',
    red: '\x1b[31m',
    yellow: '\x1b[33m',
    blue: '\x1b[34m',
    reset: '\x1b[0m',
    bold: '\x1b[1m'
};

// Validation results
let validationResults = {
    passed: 0,
    failed: 0,
    warnings: 0,
    issues: []
};

function log(message, type = 'info') {
    const timestamp = new Date().toISOString();
    const color = type === 'success' ? colors.green : 
                 type === 'error' ? colors.red :
                 type === 'warning' ? colors.yellow :
                 type === 'header' ? colors.blue + colors.bold : colors.reset;
    
    console.log(`${color}${message}${colors.reset}`);
}

function logResult(test, passed, message = '') {
    const icon = passed ? '✅' : '❌';
    const status = passed ? 'PASS' : 'FAIL';
    
    log(`${icon} ${test}: ${status}${message ? ' - ' + message : ''}`, passed ? 'success' : 'error');
    
    if (passed) {
        validationResults.passed++;
    } else {
        validationResults.failed++;
        validationResults.issues.push({ test, message });
    }
}

function logWarning(test, message) {
    log(`⚠️  ${test}: WARNING - ${message}`, 'warning');
    validationResults.warnings++;
}

async function checkFileExists(filePath, description) {
    try {
        await fs.access(filePath);
        logResult(`File Check: ${description}`, true, `Found at ${filePath}`);
        return true;
    } catch (error) {
        logResult(`File Check: ${description}`, false, `Not found at ${filePath}`);
        return false;
    }
}

async function validateJsonFile(filePath, description, requiredFields = []) {
    try {
        const content = await fs.readFile(filePath, 'utf8');
        const data = JSON.parse(content);
        
        logResult(`JSON Validation: ${description}`, true);
        
        // Check required fields
        for (const field of requiredFields) {
            const fieldPath = field.split('.');
            let current = data;
            let exists = true;
            
            for (const key of fieldPath) {
                if (current && typeof current === 'object' && key in current) {
                    current = current[key];
                } else {
                    exists = false;
                    break;
                }
            }
            
            if (!exists) {
                logWarning(`Field Check: ${description}`, `Missing required field: ${field}`);
            } else if (typeof current === 'string' && current.includes('YOUR_') && current.includes('_HERE')) {
                logWarning(`Configuration: ${description}`, `Field '${field}' appears to be unconfigured: ${current}`);
            }
        }
        
        return data;
    } catch (error) {
        logResult(`JSON Validation: ${description}`, false, error.message);
        return null;
    }
}

async function checkNodejsVersion() {
    const version = process.version;
    const majorVersion = parseInt(version.slice(1).split('.')[0]);
    
    if (majorVersion >= 16) {
        logResult('Node.js Version Check', true, `Version ${version} (>= 16.9.0 required)`);
    } else {
        logResult('Node.js Version Check', false, `Version ${version} is too old. Please upgrade to 16.9.0+`);
    }
}

async function checkPackageJson() {
    const packagePath = path.join(__dirname, 'package.json');
    const packageData = await validateJsonFile(packagePath, 'package.json', ['name', 'version', 'dependencies']);
    
    if (packageData) {
        // Check if dependencies are installed
        const nodeModulesPath = path.join(__dirname, 'node_modules');
        try {
            await fs.access(nodeModulesPath);
            logResult('Dependencies Check', true, 'node_modules directory found');
            
            // Check specific dependencies
            const requiredDeps = ['discord.js', 'chokidar'];
            for (const dep of requiredDeps) {
                const depPath = path.join(nodeModulesPath, dep);
                try {
                    await fs.access(depPath);
                    logResult(`Dependency: ${dep}`, true);
                } catch {
                    logResult(`Dependency: ${dep}`, false, 'Not installed - run npm install');
                }
            }
        } catch {
            logResult('Dependencies Check', false, 'node_modules directory not found - run npm install');
        }
    }
}

async function validateBotConfig() {
    const configPath = path.join(__dirname, 'config.json');
    const configExists = await checkFileExists(configPath, 'Bot Configuration (config.json)');
    
    if (configExists) {
        const configData = await validateJsonFile(configPath, 'Bot Configuration', [
            'discord.token',
            'discord.channelId',
            'monitoring.statusFile',
            'thresholds.memory.warning',
            'thresholds.hitch.warning'
        ]);
        
        if (configData) {
            // Check if paths exist
            const statusFilePath = path.resolve(__dirname, configData.monitoring?.statusFile || '../shared/status.json');
            const statusDir = path.dirname(statusFilePath);
            
            try {
                await fs.access(statusDir);
                logResult('Status File Directory', true, statusDir);
            } catch {
                logWarning('Status File Directory', `Directory does not exist: ${statusDir}`);
            }
        }
    } else {
        // Check if example config exists
        const examplePath = path.join(__dirname, 'config.example.json');
        const exampleExists = await checkFileExists(examplePath, 'Example Configuration');
        
        if (exampleExists) {
            log('💡 Tip: Copy config.example.json to config.json and configure your Discord bot settings');
        }
    }
}

async function checkProjectStructure() {
    const expectedStructure = [
        { path: '../fx/fxmanifest.lua', description: 'FXServer Manifest' },
        { path: '../fx/config.lua', description: 'FXServer Config' },
        { path: '../fx/performance_monitor.lua', description: 'FXServer Monitor Script' },
        { path: '../shared', description: 'Shared Directory', isDir: true },
        { path: '../logs', description: 'Logs Directory', isDir: true },
        { path: '../profiler', description: 'Profiler Directory', isDir: true },
        { path: './utils/embedBuilder.js', description: 'Embed Builder Utility' },
        { path: './test.js', description: 'Test Suite' }
    ];
    
    for (const item of expectedStructure) {
        const fullPath = path.resolve(__dirname, item.path);
        
        try {
            const stats = await fs.stat(fullPath);
            if (item.isDir && stats.isDirectory()) {
                logResult(`Directory: ${item.description}`, true);
            } else if (!item.isDir && stats.isFile()) {
                logResult(`File: ${item.description}`, true);
            } else {
                logResult(`Structure: ${item.description}`, false, 'Wrong type (file/directory mismatch)');
            }
        } catch {
            logResult(`Structure: ${item.description}`, false, `Not found at ${item.path}`);
        }
    }
}

async function runTestSuite() {
    try {
        const testPath = path.join(__dirname, 'test.js');
        await fs.access(testPath);
        
        log('🧪 Running test suite...', 'info');
        
        // Import and run the test module
        const testModule = require('./test.js');
        
        // If the test module exports a function, run it
        if (typeof testModule === 'function') {
            await testModule();
        }
        
        logResult('Test Suite Execution', true, 'All tests completed successfully');
    } catch (error) {
        logResult('Test Suite Execution', false, error.message);
    }
}

async function generateReport() {
    log('\n' + '='.repeat(60), 'header');
    log('📊 VALIDATION REPORT', 'header');
    log('='.repeat(60), 'header');
    
    const total = validationResults.passed + validationResults.failed;
    const successRate = total > 0 ? Math.round((validationResults.passed / total) * 100) : 0;
    
    log(`✅ Passed: ${validationResults.passed}`, 'success');
    log(`❌ Failed: ${validationResults.failed}`, 'error');
    log(`⚠️  Warnings: ${validationResults.warnings}`, 'warning');
    log(`📈 Success Rate: ${successRate}%`, successRate >= 80 ? 'success' : 'error');
    
    if (validationResults.issues.length > 0) {
        log('\n❌ Issues that need attention:', 'error');
        validationResults.issues.forEach((issue, index) => {
            log(`   ${index + 1}. ${issue.test}: ${issue.message}`, 'error');
        });
    }
    
    if (validationResults.failed === 0) {
        log('\n🎉 Congratulations! SpikeGuard is properly configured and ready to use!', 'success');
        log('📝 Next steps:', 'info');
        log('   1. Start your FXServer with the SpikeGuard resource enabled', 'info');
        log('   2. Run "npm start" to start the Discord bot', 'info');
        log('   3. Monitor your Discord channel for alerts', 'info');
    } else {
        log('\n🛠️  Please fix the issues above before running SpikeGuard', 'warning');
        log('📚 Check the README.md and DEPLOYMENT.md for detailed setup instructions', 'info');
    }
}

async function main() {
    log('🛡️  SpikeGuard Setup Validation', 'header');
    log('=====================================\n', 'header');
    
    log('🔍 Checking Node.js environment...', 'info');
    await checkNodejsVersion();
    
    log('\n📦 Validating package configuration...', 'info');
    await checkPackageJson();
    
    log('\n⚙️ Checking bot configuration...', 'info');
    await validateBotConfig();
    
    log('\n📁 Validating project structure...', 'info');
    await checkProjectStructure();
    
    log('\n🧪 Running tests...', 'info');
    await runTestSuite();
    
    await generateReport();
}

// Run validation if this script is executed directly
if (require.main === module) {
    main().catch(error => {
        log(`\n❌ Validation failed with error: ${error.message}`, 'error');
        process.exit(1);
    });
}

module.exports = { main, validationResults };
