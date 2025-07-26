@echo off
REM SpikeGuard Discord Bot Startup Script for Windows
REM Run this script to start the SpikeGuard monitoring bot

echo.
echo =========================================
echo  🛡️  SpikeGuard Bot Startup
echo =========================================
echo.

REM Change to bot directory
cd /d "%~dp0bot"

REM Check if Node.js is installed
node --version >nul 2>&1
if errorlevel 1 (
    echo ❌ Error: Node.js is not installed or not in PATH
    echo Please install Node.js from https://nodejs.org/
    pause
    exit /b 1
)

REM Check if dependencies are installed
if not exist "node_modules" (
    echo 📦 Installing dependencies...
    npm install
    if errorlevel 1 (
        echo ❌ Error: Failed to install dependencies
        pause
        exit /b 1
    )
)

REM Check if config.json exists
if not exist "config.json" (
    echo ⚠️  Warning: config.json not found
    echo Please copy config.example.json to config.json and configure your Discord bot
    if exist "config.example.json" (
        copy "config.example.json" "config.json"
        echo ✅ Created config.json from example
        echo Please edit config.json with your Discord bot token before running again
    )
    pause
    exit /b 1
)

REM Run the test suite first
echo 🧪 Running test suite...
node test.js
if errorlevel 1 (
    echo ❌ Test suite failed - please check configuration
    pause
    exit /b 1
)

echo.
echo ✅ Tests passed! Starting SpikeGuard bot...
echo Press Ctrl+C to stop the bot
echo.

REM Start the bot
node index.js

pause
