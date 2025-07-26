#!/bin/bash
# SpikeGuard Discord Bot Startup Script for Linux/macOS
# Run this script to start the SpikeGuard monitoring bot

echo ""
echo "========================================="
echo " 🛡️  SpikeGuard Bot Startup"
echo "========================================="
echo ""

# Change to script directory
cd "$(dirname "$0")/bot"

# Check if Node.js is installed
if ! command -v node &> /dev/null; then
    echo "❌ Error: Node.js is not installed"
    echo "Please install Node.js from https://nodejs.org/"
    exit 1
fi

echo "📋 Node.js version: $(node --version)"

# Check if dependencies are installed
if [ ! -d "node_modules" ]; then
    echo "📦 Installing dependencies..."
    npm install
    if [ $? -ne 0 ]; then
        echo "❌ Error: Failed to install dependencies"
        exit 1
    fi
fi

# Check if config.json exists
if [ ! -f "config.json" ]; then
    echo "⚠️  Warning: config.json not found"
    if [ -f "config.example.json" ]; then
        cp "config.example.json" "config.json"
        echo "✅ Created config.json from example"
        echo "Please edit config.json with your Discord bot token before running again"
    else
        echo "❌ Error: config.example.json not found"
    fi
    exit 1
fi

# Run the test suite first
echo "🧪 Running test suite..."
node test.js
if [ $? -ne 0 ]; then
    echo "❌ Test suite failed - please check configuration"
    exit 1
fi

echo ""
echo "✅ Tests passed! Starting SpikeGuard bot..."
echo "Press Ctrl+C to stop the bot"
echo ""

# Start the bot
node index.js
