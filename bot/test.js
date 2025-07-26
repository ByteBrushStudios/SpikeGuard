// SpikeGuard Test Script
// Tests the status file processing without Discord integration

const fs = require('fs').promises;
const path = require('path');

// Mock config for testing
const testConfig = {
    monitoring: {
        statusFile: '../shared/status_test.json',
        cooldownTime: 5000 // 5 seconds for testing
    },
    thresholds: {
        memory: {
            warning: 600,
            critical: 1000
        },
        hitch: {
            warning: 200,
            critical: 500
        }
    }
};

// Test data scenarios
const testScenarios = [
    {
        name: "Normal Operation",
        data: {
            memory_mb: 156.75,
            hitch_ms: 45,
            players_online: 12,
            timestamp: new Date().toISOString(),
            profiler_dumped: false,
            server_id: "Test Server"
        }
    },
    {
        name: "Memory Warning",
        data: {
            memory_mb: 650,
            hitch_ms: 45,
            players_online: 12,
            timestamp: new Date().toISOString(),
            profiler_dumped: false,
            server_id: "Test Server"
        }
    },
    {
        name: "Hitch Warning",
        data: {
            memory_mb: 156.75,
            hitch_ms: 250,
            players_online: 12,
            timestamp: new Date().toISOString(),
            profiler_dumped: true,
            server_id: "Test Server"
        }
    },
    {
        name: "Critical Alert",
        data: {
            memory_mb: 1100,
            hitch_ms: 600,
            players_online: 12,
            timestamp: new Date().toISOString(),
            profiler_dumped: true,
            server_id: "Test Server"
        }
    }
];

// Function to analyze status (copied from main bot logic)
function analyzeStatus(status) {
    const alerts = [];
    
    // Check memory usage
    if (status.memory_mb >= testConfig.thresholds.memory.critical) {
        alerts.push({
            type: 'memory',
            level: 'critical',
            message: `Critical memory usage: ${status.memory_mb}MB`,
            value: status.memory_mb
        });
    } else if (status.memory_mb >= testConfig.thresholds.memory.warning) {
        alerts.push({
            type: 'memory',
            level: 'warning',
            message: `High memory usage: ${status.memory_mb}MB`,
            value: status.memory_mb
        });
    }
    
    // Check hitch time
    if (status.hitch_ms >= testConfig.thresholds.hitch.critical) {
        alerts.push({
            type: 'hitch',
            level: 'critical',
            message: `Critical hitch detected: ${status.hitch_ms}ms`,
            value: status.hitch_ms
        });
    } else if (status.hitch_ms >= testConfig.thresholds.hitch.warning) {
        alerts.push({
            type: 'hitch',
            level: 'warning',
            message: `Hitch warning: ${status.hitch_ms}ms`,
            value: status.hitch_ms
        });
    }
    
    return alerts;
}

// Run tests
async function runTests() {
    console.log('🛡️  SpikeGuard Test Suite');
    console.log('========================\n');
    
    for (const scenario of testScenarios) {
        console.log(`📊 Testing: ${scenario.name}`);
        console.log(`   Memory: ${scenario.data.memory_mb}MB`);
        console.log(`   Hitch: ${scenario.data.hitch_ms}ms`);
        console.log(`   Players: ${scenario.data.players_online}`);
        console.log(`   Profiler Dumped: ${scenario.data.profiler_dumped}`);
        
        const alerts = analyzeStatus(scenario.data);
        
        if (alerts.length === 0) {
            console.log(`   ✅ Status: Normal - No alerts`);
        } else {
            console.log(`   🚨 Alerts: ${alerts.length}`);
            alerts.forEach(alert => {
                const emoji = alert.level === 'critical' ? '🔴' : '🟡';
                console.log(`      ${emoji} ${alert.level.toUpperCase()}: ${alert.message}`);
            });
        }
        
        console.log('');
    }
    
    // Test file reading
    try {
        const statusFilePath = path.join(__dirname, testConfig.monitoring.statusFile);
        const data = await fs.readFile(statusFilePath, 'utf8');
        const status = JSON.parse(data);
        
        console.log('📁 File Reading Test:');
        console.log(`   ✅ Successfully read status file`);
        console.log(`   📊 Data: Memory=${status.memory_mb}MB, Hitch=${status.hitch_ms}ms, Players=${status.players_online}`);
        
        const alerts = analyzeStatus(status);
        if (alerts.length > 0) {
            console.log(`   🚨 Would trigger ${alerts.length} alert(s):`);
            alerts.forEach(alert => console.log(`      - ${alert.message}`));
        } else {
            console.log(`   ✅ No alerts would be triggered`);
        }
        
    } catch (error) {
        console.log('   ❌ File reading failed:', error.message);
    }
    
    console.log('\n🎯 Test Suite Complete!');
    console.log('Next steps:');
    console.log('1. Deploy FXServer resource to test Lua script');
    console.log('2. Configure Discord bot token');
    console.log('3. Run full integration test');
}

// Run the tests
runTests().catch(console.error);
