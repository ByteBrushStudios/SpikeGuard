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
                local author = GetResourceMetadata(resourceName, "author", 0)
                local version = GetResourceMetadata(resourceName, "version", 0)
                local description = GetResourceMetadata(resourceName, "description", 0)
                local path = GetResourcePath(resourceName)
                local size = 0
                -- Optionally, try to get resource size (if possible)
                -- local handle = io.popen('du -sb "'..path..'"')
                -- if handle then size = tonumber(handle:read("*a")) or 0; handle:close() end
                table.insert(resources, {
                    name = resourceName,
                    state = state,
                    metadata = {
                        author = author,
                        version = version,
                        description = description
                    },
                    path = path,
                    -- size_bytes = size
                })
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
            -- Attempt to use the profiler command, catch access denied and inform user
            local ok, err = pcall(function()
                ExecuteCommand(string.format("profiler save %s", filename:gsub("%.json$", "")))
            end)
            if not ok or (type(err) == "string" and err:find("Access denied")) then
                print("^1[SpikeGuard ERROR]^7 Access denied for command 'profiler'. To allow SpikeGuard to use profiler commands, add this to your server.cfg:")
                print("    add_ace resource.spikeguard command.profiler allow")
            end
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

-- Add new profiler scheduling functionality
local scheduledDumps = {}
local lastScheduledCheck = 0

-- Schedule a profiler dump for a specific time or condition
function ProfilerManager.ScheduleDump(options)
    options = options or {}
    
    local dumpId = #scheduledDumps + 1
    local schedule = {
        id = dumpId,
        type = options.type or "time", -- "time", "interval", "player_count", "memory", "hitch"
        value = options.value, -- timestamp, interval ms, player count, memory threshold, hitch threshold
        name = options.name or string.format("scheduled_dump_%d", dumpId),
        recurring = options.recurring or false,
        executed = false,
        created_at = GetGameTimer()
    }
    
    table.insert(scheduledDumps, schedule)
    
    if Config.Debug then
        print(string.format("^2[SpikeGuard]^7 Scheduled profiler dump #%d: %s", dumpId, schedule.name))
    end
    
    return dumpId
end

-- Check if any scheduled dumps should be executed
function ProfilerManager.CheckScheduledDumps(performanceData)
    local currentTime = GetGameTimer()
    
    -- Don't check too frequently
    if currentTime - lastScheduledCheck < 5000 then -- 5 seconds
        return false
    end
    
    lastScheduledCheck = currentTime
    local dumpExecuted = false
    
    for i, schedule in ipairs(scheduledDumps) do
        if not schedule.executed or schedule.recurring then
            local shouldExecute = false
            
            -- Check conditions based on schedule type
            if schedule.type == "time" and schedule.value and currentTime >= schedule.value then
                shouldExecute = true
            elseif schedule.type == "interval" and schedule.value and 
                   (currentTime - schedule.created_at) % schedule.value <= 5000 then -- Within 5s window
                shouldExecute = true
            elseif schedule.type == "player_count" and schedule.value and 
                   performanceData.players_online <= schedule.value then
                shouldExecute = true
            elseif schedule.type == "memory" and schedule.value and 
                   performanceData.memory_mb >= schedule.value then
                shouldExecute = true
            elseif schedule.type == "hitch" and schedule.value and 
                   performanceData.hitch_ms >= schedule.value then
                shouldExecute = true
            end
            
            -- Execute the dump if conditions are met
            if shouldExecute then
                ProfilerManager.DumpProfiler(performanceData, "scheduled", schedule.name)
                scheduledDumps[i].executed = true
                dumpExecuted = true
                
                if Config.Debug then
                    print(string.format("^2[SpikeGuard]^7 Executed scheduled profiler dump: %s", schedule.name))
                end
                
                -- Remove non-recurring schedules
                if not schedule.recurring then
                    table.remove(scheduledDumps, i)
                    i = i - 1
                end
            end
        end
    end
    
    return dumpExecuted
end

-- Set up default scheduled dumps
function ProfilerManager.SetupDefaultSchedules()
    if Config.Profiler.ScheduledDumps then
        -- Hourly dump
        if Config.Profiler.ScheduledDumps.Hourly then
            ProfilerManager.ScheduleDump({
                type = "interval",
                value = 3600000, -- 1 hour
                name = "hourly_dump",
                recurring = true
            })
        end
        
        -- Low player count dump
        if Config.Profiler.ScheduledDumps.LowPlayerCount then
            ProfilerManager.ScheduleDump({
                type = "player_count",
                value = Config.Profiler.ScheduledDumps.LowPlayerThreshold or 5,
                name = "low_player_dump",
                recurring = true
            })
        end
        
        -- High memory dump
        if Config.Profiler.ScheduledDumps.HighMemory then
            ProfilerManager.ScheduleDump({
                type = "memory",
                value = Config.Profiler.ScheduledDumps.MemoryThreshold or 800,
                name = "high_memory_dump",
                recurring = true
            })
        end
    end
end

-- Profiler dump analysis
function ProfilerManager.AnalyzeProfilerDump(filepath)
    local success, content = pcall(function()
        local file = io.open(filepath, 'r')
        if file then
            local content = file:read('*a')
            file:close()
            return content
        end
        return nil
    end)
    
    if not success or not content then
        print(string.format("^1[SpikeGuard ERROR]^7 Failed to read profiler dump: %s", filepath))
        return nil
    end
    
    local success, data = pcall(json.decode, content)
    if not success or not data then
        print(string.format("^1[SpikeGuard ERROR]^7 Failed to parse profiler dump: %s", filepath))
        return nil
    end
    
    -- Basic analysis
    local analysis = {
        timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        dump_file = filepath,
        memory_usage = data.performance_snapshot and data.performance_snapshot.memory_mb or 0,
        hitch_ms = data.performance_snapshot and data.performance_snapshot.hitch_ms or 0,
        players_online = data.performance_snapshot and data.performance_snapshot.players_online or 0,
        resource_count = 0,
        problematic_resources = {},
        recommendations = {},
    }
    
    -- Analyze resources if available
    if data.resources and #data.resources > 0 then
        analysis.resource_count = #data.resources
        
        -- Find problematic resources based on metadata
        for _, resource in ipairs(data.resources) do
            -- This is just a placeholder - you would need actual resource-specific metrics
            -- to identify problematic resources
            if resource.metadata and resource.metadata.version == "unknown" then
                table.insert(analysis.problematic_resources, {
                    name = resource.name,
                    reason = "Missing version information"
                })
            end
        end
    end
    
    -- Generate recommendations
    if analysis.memory_usage > 800 then
        table.insert(analysis.recommendations, "Consider increasing server memory allocation")
    end
    
    if analysis.hitch_ms > 200 then
        table.insert(analysis.recommendations, "Check for resource conflicts or script errors")
    end
    
    -- Log analysis
    print(string.format("^2[SpikeGuard]^7 Profiler dump analysis complete: %s", filepath))
    if #analysis.problematic_resources > 0 then
        print(string.format("^3[SpikeGuard]^7 Detected %d potentially problematic resources:", 
            #analysis.problematic_resources))
        
        for _, resource in ipairs(analysis.problematic_resources) do
            print(string.format("  - %s (%s)", resource.name, resource.reason))
        end
    end
    
    if #analysis.recommendations > 0 then
        print("^3[SpikeGuard]^7 Recommendations:")
        for _, recommendation in ipairs(analysis.recommendations) do
            print(string.format("  - %s", recommendation))
        end
    end
    
    return analysis
end

-- Run analysis on last dump
function ProfilerManager.AnalyzeLastDump()
    -- Get most recent dump
    local mostRecentDump = nil
    local mostRecentTime = 0
    
    -- This would be better with proper file system access
    -- For now, we'll use a placeholder implementation
    if totalDumps > 0 then
        -- Find the last dump based on naming pattern
        local timestamp = os.date("!%Y-%m-%dT%H-%M-%S")
        local filename = string.format("profiler-%s.json", timestamp)
        local filepath = Config.ProfilerDir .. filename
        
        -- Try to analyze it
        return ProfilerManager.AnalyzeProfilerDump(filepath)
    else
        print("^3[SpikeGuard]^7 No profiler dumps available for analysis")
        return nil
    end
end

-- Extend the DumpProfiler function to include analysis
local originalDumpProfiler = ProfilerManager.DumpProfiler

-- Extend the Initialize function
local originalInitialize = ProfilerManager.Initialize

return ProfilerManager
