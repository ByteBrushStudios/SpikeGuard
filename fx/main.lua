local VersionManager = require('modules.version')
local PerformanceMonitor = require('modules.performance')
local ProfilerManager = require('modules.profiler')
local FileManager = require('modules.filemanager')

-- Main monitoring state
local isRunning = false
local cycleCount = 0

-- Function to perform the main monitoring cycle
function PerformMonitoringCycle()
    cycleCount = cycleCount + 1
    
    -- Collect current performance data
    local performanceData = PerformanceMonitor.CollectCurrentData()
    
    -- Check if profiler should be dumped
    local profilerDumped = ProfilerManager.CheckAndDump(performanceData)
    performanceData.profiler_dumped = profilerDumped
    
    -- Add version information to status
    performanceData.version_info = VersionManager.GetVersionInfo()
    
    -- Write status file
    local writeSuccess = FileManager.WriteStatusFile(performanceData)
    
    if writeSuccess then
        if Config.Debug then
            print(string.format("^2[SpikeGuard]^7 Cycle #%d: Memory=%.1fMB, Hitch=%dms, Players=%d", 
                cycleCount, performanceData.memory_mb, performanceData.hitch_ms, performanceData.players_online))
        end
    end
    
    -- Log significant events
    if profilerDumped then
        print(string.format("^3[SpikeGuard]^7 Performance spike detected! Hitch: %dms (threshold: %dms)", 
            performanceData.hitch_ms, Config.Profiler.DumpThreshold))
    end
    
    -- Log warnings and critical alerts
    if performanceData.performance_state.memory_critical then
        print(string.format("^1[SpikeGuard CRITICAL]^7 Memory usage critical: %.1fMB", performanceData.memory_mb))
    elseif performanceData.performance_state.memory_warning then
        print(string.format("^3[SpikeGuard WARNING]^7 Memory usage high: %.1fMB", performanceData.memory_mb))
    end
    
    if performanceData.performance_state.hitch_critical then
        print(string.format("^1[SpikeGuard CRITICAL]^7 Severe hitch detected: %dms", performanceData.hitch_ms))
    elseif performanceData.performance_state.hitch_warning then
        print(string.format("^3[SpikeGuard WARNING]^7 Hitch detected: %dms", performanceData.hitch_ms))
    end
    
    -- Periodic garbage collection
    if Config.Advanced.MemoryCheckInterval > 0 and cycleCount % Config.Advanced.MemoryCheckInterval == 0 then
        collectgarbage("collect")
        if Config.Debug then
            print("^2[SpikeGuard]^7 Performed garbage collection")
        end
    end
end

-- Main monitoring loop
CreateThread(function()
    print("^2[SpikeGuard]^7 Initializing modular performance monitor...")
    
    -- Initialize all modules
    VersionManager.Initialize()
    PerformanceMonitor.Initialize()
    ProfilerManager.Initialize()
    FileManager.Initialize()
    
    print("^2[SpikeGuard]^7 All modules initialized successfully")
    print(string.format("^2[SpikeGuard]^7 Monitoring interval: %dms", Config.MonitorInterval))
    print(string.format("^2[SpikeGuard]^7 Status file: %s", Config.StatusFile))
    print(string.format("^2[SpikeGuard]^7 Profiler directory: %s", Config.ProfilerDir))
    print(string.format("^2[SpikeGuard]^7 Thresholds - Memory: %dMB/%dMB, Hitch: %dms/%dms", 
        Config.Thresholds.MemoryWarning, Config.Thresholds.CriticalMemory,
        Config.Thresholds.HitchWarning, Config.Thresholds.CriticalHitch))
    
    -- Set running flag
    isRunning = true
    
    -- Initial monitoring cycle
    PerformMonitoringCycle()
    
    -- Main monitoring loop
    while isRunning do
        Wait(Config.MonitorInterval)
        PerformMonitoringCycle()
    end
end)

-- Console commands for manual operations
RegisterCommand('spikeguard:status', function(source, args, rawCommand)
    if source == 0 then -- Server console only
        local performanceData = PerformanceMonitor.CollectCurrentData()
        local profilerStats = ProfilerManager.GetProfilerStats()
        local versionInfo = VersionManager.GetVersionInfo()
        
        print("^2[SpikeGuard Status Report]^7")
        print(string.format("Version: v%s %s", versionInfo.current, 
            versionInfo.update_available and "(Update available: v" .. versionInfo.latest .. ")" or "(Up to date)"))
        print(string.format("Memory Usage: %.1f MB", performanceData.memory_mb))
        print(string.format("Hitch Time: %d ms", performanceData.hitch_ms))
        print(string.format("Players Online: %d", performanceData.players_online))
        print(string.format("Server Uptime: %d seconds", performanceData.uptime_seconds))
        print(string.format("Consecutive Hitches: %d", performanceData.consecutive_hitches))
        print(string.format("Profiler Dumps: %d total", profilerStats.total_dumps))
        print(string.format("Monitoring Cycles: %d", cycleCount))
        
        -- Performance analysis
        if performanceData.analysis and #performanceData.analysis.issues > 0 then
            print("^3[Performance Issues]^7")
            for _, issue in ipairs(performanceData.analysis.issues) do
                print(string.format("  - %s", issue))
            end
        end
    end
end, false)

RegisterCommand('spikeguard:dump', function(source, args, rawCommand)
    if source == 0 then -- Server console only
        print("^3[SpikeGuard]^7 Manual profiler dump requested...")
        local performanceData = PerformanceMonitor.CollectCurrentData()
        local result = ProfilerManager.ForceDump(performanceData)
        
        if result then
            print("^2[SpikeGuard]^7 Manual profiler dump completed")
        else
            print("^1[SpikeGuard]^7 Manual profiler dump failed")
        end
    end
end, false)

RegisterCommand('spikeguard:reload', function(source, args, rawCommand)
    if source == 0 then -- Server console only
        print("^3[SpikeGuard]^7 Reloading SpikeGuard...")
        
        -- Reset performance monitor state
        PerformanceMonitor.ResetState()
        
        -- Reset cycle count
        cycleCount = 0
        
        print("^2[SpikeGuard]^7 SpikeGuard reloaded successfully")
    end
end, false)

RegisterCommand('spikeguard:version', function(source, args, rawCommand)
    if source == 0 then -- Server console only
        print("^3[SpikeGuard]^7 Checking for updates...")
        VersionManager.ManualVersionCheck()
    end
end, false)

RegisterCommand('spikeguard:stats', function(source, args, rawCommand)
    if source == 0 then -- Server console only
        local fileStats = FileManager.GetFileStats()
        local profilerStats = ProfilerManager.GetProfilerStats()
        local performanceState = PerformanceMonitor.GetPerformanceState()
        
        print("^2[SpikeGuard System Statistics]^7")
        print(string.format("Status File: %s (%s)", 
            fileStats.status_file.exists and "EXISTS" or "MISSING",
            fileStats.status_file.valid and "VALID" or "INVALID"))
        print(string.format("Profiler Directory: %s", 
            fileStats.profiler_directory.writable and "WRITABLE" or "NOT WRITABLE"))
        print(string.format("Performance History: %d entries", performanceState.history_size))
        print(string.format("Total Profiler Dumps: %d", profilerStats.total_dumps))
        print(string.format("Monitoring Cycles: %d", cycleCount))
        
        if performanceState.trends.available then
            print(string.format("Recent Trends (%d minutes):", performanceState.trends.period_minutes))
            print(string.format("  Average Memory: %.1f MB", performanceState.trends.average_memory_mb))
            print(string.format("  Average Hitch: %.1f ms", performanceState.trends.average_hitch_ms))
            print(string.format("  Max Hitch: %d ms", performanceState.trends.max_hitch_ms))
        end
    end
end, false)

-- Event handlers for external integration
RegisterNetEvent('spikeguard:requestStatus')
AddEventHandler('spikeguard:requestStatus', function()
    local source = source
    local performanceData = PerformanceMonitor.CollectCurrentData()
    
    TriggerClientEvent('spikeguard:statusResponse', source, {
        memory_mb = performanceData.memory_mb,
        hitch_ms = performanceData.hitch_ms,
        players_online = performanceData.players_online,
        uptime_seconds = performanceData.uptime_seconds,
        consecutive_hitches = performanceData.consecutive_hitches,
        performance_state = performanceData.performance_state,
        version_info = performanceData.version_info
    })
end)

-- Export functions for external use (using module functions)
exports('GetMemoryUsage', function() return PerformanceMonitor.GetMemoryUsage() end)
exports('GetHitchWarning', function() return PerformanceMonitor.GetHitchWarning() end)
exports('GetPlayersCount', function() return PerformanceMonitor.GetPlayersCount() end)
exports('GetServerUptime', function() return PerformanceMonitor.GetServerUptime() end)
exports('GetServerMetrics', function() return PerformanceMonitor.GetServerMetrics() end)
exports('ForceProfilerDump', function() 
    local performanceData = PerformanceMonitor.CollectCurrentData()
    return ProfilerManager.ForceDump(performanceData)
end)
exports('GetVersionInfo', function() return VersionManager.GetVersionInfo() end)
exports('GetPerformanceState', function() return PerformanceMonitor.GetPerformanceState() end)

-- Cleanup on resource stop
AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() == resourceName then
        isRunning = false
        print("^3[SpikeGuard]^7 Modular performance monitor stopped")
    end
end)
