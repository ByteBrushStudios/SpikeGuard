-- SpikeGuard Performance Monitoring Module
-- Handles all performance data collection and analysis

local PerformanceMonitor = {}

-- Internal state
local startTime = GetGameTimer()
local lastHitchTime = 0
local consecutiveHitches = 0
local performanceHistory = {}
local maxHistorySize = 100

-- Hitch warning polling state
local lastWarningMsg = ""
local lastHitchDetected = 0

local lastTickTime = GetGameTimer()
local lastMeasuredHitch = 0

-- Performance data collection functions
function PerformanceMonitor.GetMemoryUsage()
    local memoryUsage = collectgarbage("count") / 1024 -- Convert KB to MB
    return math.floor(memoryUsage * 100) / 100 -- Round to 2 decimal places
end

-- Replace GetHitchWarning with real measurement:
function PerformanceMonitor.GetHitchWarning()
    local now = GetGameTimer()
    local interval = now - lastTickTime
    lastTickTime = now
    lastMeasuredHitch = interval
    return interval
end

function PerformanceMonitor.GetPlayersCount()
    return #GetPlayers()
end

function PerformanceMonitor.GetUTCTimestamp()
    return os.date("!%Y-%m-%dT%H:%M:%SZ")
end

function PerformanceMonitor.GetServerUptime()
    return math.floor((GetGameTimer() - startTime) / 1000)
end

function PerformanceMonitor.GetResourceCount()
    local count = 0
    pcall(function()
        for i = 0, GetNumResources() - 1 do
            local resourceName = GetResourceByFindIndex(i)
            if resourceName and GetResourceState(resourceName) == 'started' then
                count = count + 1
            end
        end
    end)
    return count
end

function PerformanceMonitor.GetServerMetrics()
    local metrics = {
        uptime_seconds = PerformanceMonitor.GetServerUptime(),
        tick_count = GetGameTimer(),
        resource_count = PerformanceMonitor.GetResourceCount(),
        script_count = PerformanceMonitor.GetResourceCount(), -- Approximate
        garbage_collection = {
            memory_kb = collectgarbage("count"),
            last_collection = 0 -- Could be enhanced
        }
    }
    
    return metrics
end

-- Performance analysis functions
function PerformanceMonitor.AnalyzePerformance(currentData)
    local analysis = {
        severity = "normal",
        issues = {},
        recommendations = {},
        trends = {}
    }
    
    -- Memory analysis
    if currentData.memory_mb >= Config.Thresholds.CriticalMemory then
        analysis.severity = "critical"
        table.insert(analysis.issues, string.format("Critical memory usage: %.1fMB", currentData.memory_mb))
        table.insert(analysis.recommendations, "Immediate memory optimization required")
    elseif currentData.memory_mb >= Config.Thresholds.MemoryWarning then
        if analysis.severity ~= "critical" then analysis.severity = "warning" end
        table.insert(analysis.issues, string.format("High memory usage: %.1fMB", currentData.memory_mb))
        table.insert(analysis.recommendations, "Monitor memory-intensive resources")
    end
    
    -- Hitch analysis
    if currentData.hitch_ms >= Config.Thresholds.CriticalHitch then
        analysis.severity = "critical"
        table.insert(analysis.issues, string.format("Critical hitch detected: %dms", currentData.hitch_ms))
        table.insert(analysis.recommendations, "Check for script performance issues")
    elseif currentData.hitch_ms >= Config.Thresholds.HitchWarning then
        if analysis.severity ~= "critical" then analysis.severity = "warning" end
        table.insert(analysis.issues, string.format("Hitch warning: %dms", currentData.hitch_ms))
        table.insert(analysis.recommendations, "Monitor server load")
    end
    
    -- Consecutive hitch analysis
    if consecutiveHitches >= Config.Advanced.ConsecutiveHitchThreshold then
        if analysis.severity == "normal" then analysis.severity = "warning" end
        table.insert(analysis.issues, string.format("Consecutive hitches detected: %d", consecutiveHitches))
        table.insert(analysis.recommendations, "Check for resource conflicts or heavy scripts")
    end
    
    -- Player load analysis
    local maxClients = GetConvarInt("sv_maxclients", 32)
    local playerLoad = (currentData.players_online / maxClients) * 100
    if playerLoad > 90 then
        table.insert(analysis.trends, string.format("High player load: %.1f%%", playerLoad))
    end
    
    return analysis
end

function PerformanceMonitor.UpdateConsecutiveHitches(currentHitch)
    if currentHitch > Config.Thresholds.HitchWarning then
        if lastHitchTime > Config.Thresholds.HitchWarning then
            consecutiveHitches = consecutiveHitches + 1
        else
            consecutiveHitches = 1
        end
    else
        consecutiveHitches = 0
    end
    lastHitchTime = currentHitch
end

function PerformanceMonitor.AddToHistory(performanceData)
    table.insert(performanceHistory, {
        timestamp = performanceData.timestamp,
        memory_mb = performanceData.memory_mb,
        hitch_ms = performanceData.hitch_ms,
        players_online = performanceData.players_online,
        consecutive_hitches = consecutiveHitches
    })
    
    -- Maintain history size
    if #performanceHistory > maxHistorySize then
        table.remove(performanceHistory, 1)
    end
end

function PerformanceMonitor.GetPerformanceTrends()
    if #performanceHistory < 5 then
        return {
            available = false,
            reason = "Insufficient data"
        }
    end
    
    local recent = {}
    for i = math.max(1, #performanceHistory - 9), #performanceHistory do
        table.insert(recent, performanceHistory[i])
    end
    
    local avgMemory = 0
    local avgHitch = 0
    local maxHitch = 0
    
    for _, entry in ipairs(recent) do
        avgMemory = avgMemory + entry.memory_mb
        avgHitch = avgHitch + entry.hitch_ms
        maxHitch = math.max(maxHitch, entry.hitch_ms)
    end
    
    avgMemory = avgMemory / #recent
    avgHitch = avgHitch / #recent
    
    return {
        available = true,
        period_minutes = #recent * (Config.MonitorInterval / 60000),
        average_memory_mb = math.floor(avgMemory * 100) / 100,
        average_hitch_ms = math.floor(avgHitch * 100) / 100,
        max_hitch_ms = maxHitch,
        data_points = #recent
    }
end

function PerformanceMonitor.CollectCurrentData()
    local memoryUsage = PerformanceMonitor.GetMemoryUsage()
    local hitchTime = PerformanceMonitor.GetHitchWarning()
    local playersCount = PerformanceMonitor.GetPlayersCount()
    local timestamp = PerformanceMonitor.GetUTCTimestamp()
    local serverMetrics = PerformanceMonitor.GetServerMetrics()
    
    -- Update consecutive hitches tracking
    PerformanceMonitor.UpdateConsecutiveHitches(hitchTime)
    
    local currentData = {
        memory_mb = memoryUsage,
        hitch_ms = hitchTime,
        players_online = playersCount,
        timestamp = timestamp,
        server_id = GetConvar("sv_hostname", "Unknown Server"),
        uptime_seconds = serverMetrics.uptime_seconds,
        consecutive_hitches = consecutiveHitches,
        server_metrics = serverMetrics,
        performance_state = {
            memory_critical = memoryUsage >= Config.Thresholds.CriticalMemory,
            memory_warning = memoryUsage >= Config.Thresholds.MemoryWarning,
            hitch_critical = hitchTime >= Config.Thresholds.CriticalHitch,
            hitch_warning = hitchTime >= Config.Thresholds.HitchWarning
        },
        server_info = {
            max_clients = GetConvarInt("sv_maxclients", 32),
            endpoint = GetConvar("sv_endpoint", "Unknown"),
            version = GetConvar("version", "Unknown"),
            resource_count = serverMetrics.resource_count
        }
    }
    
    -- Add performance analysis
    currentData.analysis = PerformanceMonitor.AnalyzePerformance(currentData)
    
    -- Add to history
    PerformanceMonitor.AddToHistory(currentData)
    
    return currentData
end

function PerformanceMonitor.GetPerformanceState()
    return {
        consecutive_hitches = consecutiveHitches,
        last_hitch_time = lastHitchTime,
        history_size = #performanceHistory,
        trends = PerformanceMonitor.GetPerformanceTrends(),
        uptime_seconds = PerformanceMonitor.GetServerUptime()
    }
end

function PerformanceMonitor.ResetState()
    consecutiveHitches = 0
    lastHitchTime = 0
    startTime = GetGameTimer()
    performanceHistory = {}
    print("^2[SpikeGuard]^7 Performance monitor state reset")
end

function PerformanceMonitor.SetupHitchCapture()
    -- Create a thread that can be called from the server to report hitches
    RegisterServerEvent('hitch:reported')
    AddEventHandler('hitch:reported', function(hitchTime)
        _G.lastThreadHitch = tonumber(hitchTime) or 0
        
        if Config.Debug then
            print(string.format("^3[SpikeGuard]^7 Thread hitch detected: %dms", _G.lastThreadHitch))
        end
        
        -- Check if we need to perform an immediate profiler dump for severe hitches
        if _G.lastThreadHitch >= Config.Thresholds.CriticalHitch then
            -- Force a cycle to capture this immediately
            TriggerEvent('spikeguard:hitchDetected', _G.lastThreadHitch)
        end
    end)
    
    -- Initialize global variable
    _G.lastThreadHitch = 0
end

-- Fallback for GetLastWarningMessage if not defined by the environment
if not GetLastWarningMessage then
    function GetLastWarningMessage()
        return ""
    end
end

-- Poll for native hitch warnings in a background thread
function PerformanceMonitor.StartHitchPolling()
    CreateThread(function()
        while true do
            Wait(1000)
            local msg = GetLastWarningMessage and GetLastWarningMessage() or ""
            if msg ~= "" and msg ~= lastWarningMsg then
                local hitch = msg:match("hitch warning: timer interval of (%d+) milliseconds")
                if hitch then
                    local hitchValue = tonumber(hitch)
                    if hitchValue and hitchValue > 0 then
                        lastHitchDetected = hitchValue
                        _G.lastThreadHitch = hitchValue
                        TriggerEvent('spikeguard:hitchDetected', hitchValue)
                        if Config.Debug then
                            print(string.format("^3[SpikeGuard]^7 Native hitch detected: %dms", hitchValue))
                        end
                    end
                end
                lastWarningMsg = msg
            end
        end
    end)
end

-- Allow external scripts to report hitches
function PerformanceMonitor.ReportHitch(hitchValue)
    hitchValue = tonumber(hitchValue) or 0
    if hitchValue > 0 then
        _G.lastThreadHitch = hitchValue
        TriggerEvent('spikeguard:hitchDetected', hitchValue)
        if Config.Debug then
            print(string.format("^3[SpikeGuard]^7 External hitch reported: %dms", hitchValue))
        end
    end
end

function PerformanceMonitor.Initialize()
    print("^2[SpikeGuard]^7 Performance Monitor initialized")
    print(string.format("^2[SpikeGuard]^7 History size limit: %d entries", maxHistorySize))
    PerformanceMonitor.SetupHitchCapture()
    PerformanceMonitor.StartHitchPolling()
    collectgarbage("collect")
end

return PerformanceMonitor
