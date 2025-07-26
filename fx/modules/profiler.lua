-- SpikeGuard Profiler Module
-- Handles profiler dump generation and analysis

local ProfilerManager = {}

-- Internal state
local lastDumpTime = 0
local dumpCooldown = 30000 -- 30 seconds minimum between dumps
local totalDumps = 0

-- Utility functions
local function EnsureDirectoryExists(dirPath)
    local success = pcall(function()
        os.execute('mkdir "' .. dirPath .. '" 2>nul') -- Windows
        os.execute('mkdir -p "' .. dirPath .. '" 2>/dev/null') -- Linux
    end)
    return success
end

local function SafeWriteFile(filepath, content)
    local success, error = pcall(function()
        local file = io.open(filepath, 'w')
        if file then
            file:write(content)
            file:close()
            return true
        else
            print(string.format("^1[SpikeGuard ERROR]^7 Could not open file: %s", filepath))
            return false
        end
    end)
    
    if not success then
        print(string.format("^1[SpikeGuard ERROR]^7 File write failed: %s", error))
        return false
    end
    
    return success
end

-- Main profiler functions
function ProfilerManager.ShouldDumpProfiler(hitchTime, forceCheck)
    if not Config.Profiler.AutoDump then
        return false
    end
    
    -- Check cooldown unless forced
    if not forceCheck then
        local currentTime = GetGameTimer()
        if (currentTime - lastDumpTime) < dumpCooldown then
            return false
        end
    end
    
    -- Check threshold
    if Config.Profiler.DumpOnHitch and hitchTime >= Config.Profiler.DumpThreshold then
        return true
    end
    
    return false
end

function ProfilerManager.GenerateProfilerData(performanceData, trigger, triggerValue)
    local timestamp = os.date("!%Y-%m-%dT%H-%M-%S")
    
    local profilerData = {
        -- Basic information
        dump_id = string.format("spikeguard_%s_%d", timestamp, totalDumps + 1),
        timestamp = performanceData.timestamp or os.date("!%Y-%m-%dT%H:%M:%SZ"),
        trigger = trigger or "manual_dump",
        trigger_value = triggerValue,
        threshold = Config.Profiler.DumpThreshold,
        
        -- Performance snapshot
        performance_snapshot = {
            memory_mb = performanceData.memory_mb,
            hitch_ms = performanceData.hitch_ms,
            players_online = performanceData.players_online,
            consecutive_hitches = performanceData.consecutive_hitches,
            uptime_seconds = performanceData.uptime_seconds
        },
        
        -- Server information
        server_info = performanceData.server_info or {
            hostname = GetConvar("sv_hostname", "Unknown Server"),
            max_clients = GetConvarInt("sv_maxclients", 32),
            endpoint = GetConvar("sv_endpoint", "Unknown"),
            version = GetConvar("version", "Unknown")
        },
        
        -- Detailed metrics
        server_metrics = performanceData.server_metrics or {},
        
        -- Analysis results
        analysis = performanceData.analysis or {},
        
        -- Resource information
        resources = ProfilerManager.GetResourceInfo(),
        
        -- System information
        system_info = {
            platform = os.getenv("OS") or "Unknown",
            lua_version = _VERSION,
            fxserver_version = GetConvar("version", "Unknown"),
            resource_version = GetResourceMetadata(GetCurrentResourceName(), "version", 0) or "Unknown"
        },
        
        -- Profiler metadata
        profiler_meta = {
            generated_by = "SpikeGuard",
            dump_count = totalDumps + 1,
            cooldown_remaining = math.max(0, dumpCooldown - (GetGameTimer() - lastDumpTime)),
            auto_dump_enabled = Config.Profiler.AutoDump,
            dump_threshold = Config.Profiler.DumpThreshold
        }
    }
    
    -- Add FXServer profiler integration info
    profilerData.fx_profiler = {
        integration_note = "Use FXServer console commands for detailed profiler data",
        suggested_commands = {
            "profiler start",
            string.format("profiler save profiler_%s", timestamp),
            "profiler stop"
        },
        profiler_file_would_be = string.format("profiler_%s.json", timestamp)
    }
    
    return profilerData
end

function ProfilerManager.GetResourceInfo()
    local resources = {}
    
    pcall(function()
        for i = 0, GetNumResources() - 1 do
            local resourceName = GetResourceByFindIndex(i)
            if resourceName then
                local state = GetResourceState(resourceName)
                if state == 'started' then
                    table.insert(resources, {
                        name = resourceName,
                        state = state,
                        metadata = {
                            author = GetResourceMetadata(resourceName, "author", 0),
                            version = GetResourceMetadata(resourceName, "version", 0),
                            description = GetResourceMetadata(resourceName, "description", 0)
                        }
                    })
                end
            end
        end
    end)
    
    return resources
end

function ProfilerManager.DumpProfiler(performanceData, trigger, triggerValue)
    -- Check if we should dump
    if not ProfilerManager.ShouldDumpProfiler(triggerValue or 0, trigger == "manual") then
        return false
    end
    
    local timestamp = os.date("!%Y-%m-%dT%H-%M-%S")
    local filename = string.format("profiler-%s.json", timestamp)
    local filepath = Config.ProfilerDir .. filename
    
    -- Ensure profiler directory exists
    EnsureDirectoryExists(Config.ProfilerDir)
    
    -- Generate profiler data
    local profilerData = ProfilerManager.GenerateProfilerData(performanceData, trigger, triggerValue)
    
    -- Convert to JSON with indentation
    local jsonString = json.encode(profilerData, { indent = true })
    
    -- Write profiler dump
    local success = SafeWriteFile(filepath, jsonString)
    
    if success then
        totalDumps = totalDumps + 1
        lastDumpTime = GetGameTimer()
        
        print(string.format("^2[SpikeGuard]^7 Profiler dump #%d saved: %s", totalDumps, filepath))
        
        -- Try to trigger FXServer's built-in profiler
        pcall(function()
            ExecuteCommand(string.format("profiler save %s", filename:gsub("%.json$", "")))
        end)
        
        -- Trigger event for other systems
        TriggerEvent('spikeguard:profilerDumped', {
            filename = filename,
            filepath = filepath,
            trigger = trigger,
            trigger_value = triggerValue,
            dump_count = totalDumps
        })
        
        return true
    else
        print(string.format("^1[SpikeGuard ERROR]^7 Failed to dump profiler: %s", filepath))
        return false
    end
end

function ProfilerManager.ForceDump(performanceData)
    print("^3[SpikeGuard]^7 Forcing profiler dump...")
    return ProfilerManager.DumpProfiler(performanceData, "manual", 9999)
end

function ProfilerManager.CheckAndDump(performanceData)
    local hitchTime = performanceData.hitch_ms or 0
    
    if ProfilerManager.ShouldDumpProfiler(hitchTime, false) then
        return ProfilerManager.DumpProfiler(performanceData, "hitch_threshold_exceeded", hitchTime)
    end
    
    return false
end

function ProfilerManager.GetProfilerStats()
    return {
        total_dumps = totalDumps,
        last_dump_time = lastDumpTime,
        cooldown_remaining = math.max(0, dumpCooldown - (GetGameTimer() - lastDumpTime)),
        auto_dump_enabled = Config.Profiler.AutoDump,
        dump_threshold = Config.Profiler.DumpThreshold,
        profiler_directory = Config.ProfilerDir
    }
end

function ProfilerManager.CleanOldDumps(maxAge)
    -- This would require file system operations that might not be available
    -- For now, just log a suggestion
    print(string.format("^3[SpikeGuard]^7 Suggestion: Clean profiler dumps older than %d days", maxAge or 30))
    print(string.format("^3[SpikeGuard]^7 Directory: %s", Config.ProfilerDir))
end

function ProfilerManager.Initialize()
    print("^2[SpikeGuard]^7 Profiler Manager initialized")
    print(string.format("^2[SpikeGuard]^7 Auto-dump: %s", Config.Profiler.AutoDump and "enabled" or "disabled"))
    print(string.format("^2[SpikeGuard]^7 Dump threshold: %dms", Config.Profiler.DumpThreshold))
    print(string.format("^2[SpikeGuard]^7 Cooldown: %ds", dumpCooldown / 1000))
    
    -- Ensure profiler directory exists
    EnsureDirectoryExists(Config.ProfilerDir)
end

return ProfilerManager
