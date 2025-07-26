const { Client, GatewayIntentBits, Collection } = require('discord.js');
const fs = require('fs').promises;
const path = require('path');
const chokidar = require('chokidar');
const config = require('./config.json');
const { createEmbed } = require('./utils/embedBuilder');

// Create Discord client
const client = new Client({
    intents: [
        GatewayIntentBits.Guilds,
        GatewayIntentBits.GuildMessages,
        GatewayIntentBits.MessageContent
    ]
});

// State management
let lastStatus = null;
let lastAlertTime = {
    memory: 0,
    hitch: 0
};

// File paths
const statusFilePath = path.join(__dirname, config.monitoring.statusFile);

// Utility function to check if enough time has passed for cooldown
function canSendAlert(type) {
    const now = Date.now();
    const lastAlert = lastAlertTime[type] || 0;
    return (now - lastAlert) >= config.monitoring.cooldownTime;
}

// Function to update last alert time
function updateAlertTime(type) {
    lastAlertTime[type] = Date.now();
}

// Function to analyze status and determine if alert is needed
function analyzeStatus(status) {
    const alerts = [];
    
    // Check memory usage
    if (status.memory_mb >= config.thresholds.memory.critical) {
        alerts.push({
            type: 'memory',
            level: 'critical',
            message: `Critical memory usage: ${status.memory_mb}MB`,
            value: status.memory_mb
        });
    } else if (status.memory_mb >= config.thresholds.memory.warning) {
        alerts.push({
            type: 'memory',
            level: 'warning',
            message: `High memory usage: ${status.memory_mb}MB`,
            value: status.memory_mb
        });
    }
    
    // Check hitch time
    if (status.hitch_ms >= config.thresholds.hitch.critical) {
        alerts.push({
            type: 'hitch',
            level: 'critical',
            message: `Critical hitch detected: ${status.hitch_ms}ms`,
            value: status.hitch_ms
        });
    } else if (status.hitch_ms >= config.thresholds.hitch.warning) {
        alerts.push({
            type: 'hitch',
            level: 'warning',
            message: `Hitch warning: ${status.hitch_ms}ms`,
            value: status.hitch_ms
        });
    }
    
    return alerts;
}

// Function to process status file changes
async function processStatusUpdate() {
    try {
        const data = await fs.readFile(statusFilePath, 'utf8');
        const status = JSON.parse(data);
        
        // Analyze for alerts
        const alerts = analyzeStatus(status);
        
        // Send alerts if conditions are met
        for (const alert of alerts) {
            if (canSendAlert(alert.type)) {
                await sendAlert(status, alert);
                updateAlertTime(alert.type);
            }
        }
        
        lastStatus = status;
        
    } catch (error) {
        console.error('Error processing status update:', error);
    }
}

// Function to send alert to Discord
async function sendAlert(status, alert) {
    try {
        const channel = client.channels.cache.get(config.discord.channelId);
        if (!channel) {
            console.error('Discord channel not found');
            return;
        }
        
        const embed = createEmbed(status, alert);
        await channel.send({ embeds: [embed] });
        
        console.log(`Alert sent: ${alert.message}`);
        
    } catch (error) {
        console.error('Error sending alert:', error);
    }
}

// Discord bot events
client.once('ready', () => {
    console.log(`SpikeGuard bot logged in as ${client.user.tag}`);
    
    // Start watching status file
    const watcher = chokidar.watch(statusFilePath);
    watcher.on('change', processStatusUpdate);
    
    console.log(`Watching status file: ${statusFilePath}`);
});

// Slash command handling (placeholder)
client.on('interactionCreate', async (interaction) => {
    if (!interaction.isChatInputCommand()) return;
    
    if (interaction.commandName === 'spikeguard') {
        // TODO: Implement slash commands
        await interaction.reply('SpikeGuard status command - Coming soon!');
    }
});

// Error handling
client.on('error', (error) => {
    console.error('Discord client error:', error);
});

process.on('unhandledRejection', (error) => {
    console.error('Unhandled promise rejection:', error);
});

// Start the bot
if (config.discord.token === 'YOUR_BOT_TOKEN_HERE') {
    console.error('Please configure your Discord bot token in config.json');
    process.exit(1);
}

client.login(config.discord.token);
