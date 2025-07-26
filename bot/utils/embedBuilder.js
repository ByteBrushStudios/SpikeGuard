const { EmbedBuilder } = require('discord.js');
const config = require('../config.json');

/**
 * Creates a Discord embed for SpikeGuard alerts
 * @param {Object} status - The status data from FXServer
 * @param {Object} alert - The alert information
 * @returns {EmbedBuilder} Discord embed
 */
function createEmbed(status, alert) {
    const embed = new EmbedBuilder()
        .setTitle('🛡️ SpikeGuard Alert')
        .setTimestamp(new Date(status.timestamp))
        .setFooter({ text: 'SpikeGuard Monitoring System' });
    
    // Set color based on alert level
    if (alert.level === 'critical') {
        embed.setColor(config.alerts.embedColors.critical);
    } else if (alert.level === 'warning') {
        embed.setColor(config.alerts.embedColors.warning);
    } else {
        embed.setColor(config.alerts.embedColors.info);
    }
    
    // Add description
    embed.setDescription(alert.message);
    
    // Add fields
    embed.addFields(
        { name: '🧠 Memory Usage', value: `${status.memory_mb} MB`, inline: true },
        { name: '⚡ Hitch Time', value: `${status.hitch_ms} ms`, inline: true },
        { name: '👥 Players Online', value: `${status.players_online}`, inline: true }
    );
    
    // Add server info if available
    if (status.server_id) {
        embed.addFields(
            { name: '🖥️ Server', value: status.server_id, inline: false }
        );
    }
    
    // Add profiler info if dumped
    if (status.profiler_dumped) {
        embed.addFields(
            { name: '🔥 Profiler Status', value: 'PROFILER DUMPED', inline: false }
        );
    }
    
    return embed;
}

/**
 * Creates a status embed for /spikeguard status command
 * @param {Object} status - The status data from FXServer
 * @returns {EmbedBuilder} Discord embed
 */
function createStatusEmbed(status) {
    const embed = new EmbedBuilder()
        .setTitle('📊 SpikeGuard Status')
        .setColor(config.alerts.embedColors.info)
        .setTimestamp(new Date(status.timestamp))
        .setFooter({ text: 'SpikeGuard Monitoring System' });
    
    // Determine status indicators
    const memoryStatus = status.memory_mb >= config.thresholds.memory.critical ? '🔴' : 
                        status.memory_mb >= config.thresholds.memory.warning ? '🟡' : '🟢';
    
    const hitchStatus = status.hitch_ms >= config.thresholds.hitch.critical ? '🔴' : 
                       status.hitch_ms >= config.thresholds.hitch.warning ? '🟡' : '🟢';
    
    embed.addFields(
        { name: `${memoryStatus} Memory Usage`, value: `${status.memory_mb} MB`, inline: true },
        { name: `${hitchStatus} Hitch Time`, value: `${status.hitch_ms} ms`, inline: true },
        { name: '👥 Players Online', value: `${status.players_online}`, inline: true }
    );
    
    if (status.server_id) {
        embed.addFields(
            { name: '🖥️ Server', value: status.server_id, inline: false }
        );
    }
    
    return embed;
}

module.exports = {
    createEmbed,
    createStatusEmbed
};
