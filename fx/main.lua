-- Load modules directly using path concatenation instead of package.path
local resourcePath = GetResourcePath(GetCurrentResourceName())

-- Now require the modules using direct paths
local VersionManager = LoadResourceFile(GetCurrentResourceName(), 'modules/version.lua')
VersionManager = load(VersionManager)()

local PerformanceMonitor = LoadResourceFile(GetCurrentResourceName(), 'modules/performance.lua')
PerformanceMonitor = load(PerformanceMonitor)()

local ProfilerManager = LoadResourceFile(GetCurrentResourceName(), 'modules/profiler.lua')
ProfilerManager = load(ProfilerManager)()

local FileManager = LoadResourceFile(GetCurrentResourceName(), 'modules/filemanager.lua')
FileManager = load(FileManager)()

-- Load the new ResourceMonitor module
local ResourceMonitor = LoadResourceFile(GetCurrentResourceName(), 'monitors/resources.lua')
ResourceMonitor = load(ResourceMonitor)()

-- Store performance monitor in global for other modules to access
_G.PerformanceMonitor = PerformanceMonitor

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

    -- Write status file (always, every cycle)
    local writeSuccess = FileManager.WriteStatusFile(performanceData)

    -- Log every monitoring cycle (consistent logging)
    FileManager.WriteLogEntry({
        type = "monitor",
        timestamp = performanceData.timestamp,
        memory_mb = performanceData.memory_mb,
        hitch_ms = performanceData.hitch_ms,
        players_online = performanceData.players_online,
        uptime_seconds = performanceData.uptime_seconds,
        consecutive_hitches = performanceData.consecutive_hitches,
        profiler_dumped = profilerDumped,
        severity = performanceData.analysis and performanceData.analysis.severity or "normal",
        issues = performanceData.analysis and performanceData.analysis.issues or {},
        cycle = cycleCount
    })

    if not writeSuccess then
        FileManager.WriteLogEntry({
            type = "error",
            timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            message = "Failed to write status file",
            details = { path = Config.StatusFile }
        })
    end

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

    -- Ensure directories exist before initializing modules
    -- This is important because modules may depend on these directories
    if FileManager.CreateDirectoryStructure then
        local dirsCreated, failures = FileManager.CreateDirectoryStructure()
        if #failures > 0 then
            print("^1[SpikeGuard WARNING]^7 Some directories could not be created!")
        end
    end

    -- Initialize all modules
    FileManager.Initialize() -- Initialize FileManager first since other modules may use it
    VersionManager.Initialize()
    PerformanceMonitor.Initialize()
    ProfilerManager.Initialize()
    ResourceMonitor.Initialize() -- Initialize our new module
    
    -- Log startup
    if FileManager.WriteLogEntry then
        FileManager.WriteLogEntry({
            type = "startup",
            message = "SpikeGuard initialized",
            details = {
                resource_path = GetResourcePath(GetCurrentResourceName()),
                monitoring_interval = Config.MonitorInterval
            }
        })
    end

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
        local before = GetGameTimer()
        Wait(Config.MonitorInterval)
        local after = GetGameTimer()
        local waitDelta = after - before

        -- Detect if our own monitoring loop is causing a spike
        if waitDelta > (Config.MonitorInterval + 100) then
            print(string.format("^1[SpikeGuard WARNING]^7 Monitoring loop delay detected: waited %dms (expected %dms). This may indicate SpikeGuard-induced hitching.", waitDelta, Config.MonitorInterval))
            FileManager.WriteLogEntry({
                type = "self_hitch_warning",
                timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
                message = "SpikeGuard monitoring loop delay detected",
                waited_ms = waitDelta,
                expected_ms = Config.MonitorInterval
            })
        end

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

-- Cleanup on resource stop
AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() == resourceName then
        isRunning = false
        print("^3[SpikeGuard]^7 Modular performance monitor stopped")
    end
end)

-- Create a thread to monitor for and respond to critical hitches
CreateThread(function()
    -- Wait for initialization
    Wait(1000)

    -- Register an event that can be triggered from other resources or the console
    RegisterServerEvent('spikeguard:hitchDetected')
    AddEventHandler('spikeguard:hitchDetected', function(hitchValue)
        if type(hitchValue) == "number" and hitchValue >= Config.Thresholds.HitchWarning then
            -- Log the hitch
            print(string.format("^3[SpikeGuard]^7 External hitch detected: %dms", hitchValue))

            -- Force a performance data collection
            local performanceData = PerformanceMonitor.CollectCurrentData()

            -- Override the hitch value with the reported one if it's higher
            if hitchValue > performanceData.hitch_ms then
                performanceData.hitch_ms = hitchValue
                performanceData.performance_state.hitch_warning = hitchValue >= Config.Thresholds.HitchWarning
                performanceData.performance_state.hitch_critical = hitchValue >= Config.Thresholds.CriticalHitch
            end

            -- Create a special profiler dump for this hitch if it's critical
            if hitchValue >= Config.Thresholds.CriticalHitch then
                ProfilerManager.DumpProfiler(performanceData, "external_hitch_detected", hitchValue)

                -- Write to log file immediately
                FileManager.WriteLogEntry({
                    type = "critical_hitch",
                    timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
                    hitch_ms = hitchValue,
                    memory_mb = performanceData.memory_mb,
                    players_online = performanceData.players_online,
                    severity = "critical"
                })
            end
        end
    end)
end)

-- Add a console command to manually report a hitch (for testing)
RegisterCommand('hitchreport', function(source, args, rawCommand)
    local hitchValue = tonumber(args[1]) or 0
    TriggerEvent('spikeguard:hitchDetected', hitchValue)
    print(string.format("^3[SpikeGuard]^7 Manually reported hitch: %dms", hitchValue))
end, true)

RegisterCommand('spikeguard:resources', function(source, args, rawCommand)
    if source == 0 then -- Server console only
        local healthReport = ResourceMonitor.GetResourceHealthReport()
        print("^2[SpikeGuard Resource Health Report]^7")
        print(string.format("Total Resources: %d", healthReport.total_resources))
        print(string.format("Started: %d | Stopped: %d | Restarted: %d",
            healthReport.started_resources,
            healthReport.stopped_resources,
            healthReport.restarted_resources))
        if #healthReport.problematic_resources > 0 then
            print("^3[Problematic Resources]^7")
            for _, resource in ipairs(healthReport.problematic_resources) do
                print(string.format("  - %s (restarted %d times)", resource.name, resource.restart_count))
            end
        end
    end
end, false)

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
exports('ReportHitch', function(hitchValue)
    PerformanceMonitor.ReportHitch(hitchValue)
end)