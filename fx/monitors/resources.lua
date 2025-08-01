-- SpikeGuard Resource Monitoring Module
-- Handles resource tracking, health checks, and dependency mapping

local ResourceMonitor = {}

-- Internal state
local resourceStates = {}
local resourceStartTimes = {}
local resourceRestarts = {}
local resourceMetrics = {}
local resourceDependencies = {}
local lastScanTime = 0
local scanInterval = 60000 -- 1 minute

-- Resource event handlers
local function OnResourceStart(resourceName)
    if resourceName == GetCurrentResourceName() then return end
    
    local currentTime = GetGameTimer()
    resourceStates[resourceName] = "started"
    resourceStartTimes[resourceName] = currentTime
    
    -- Check if this is a restart
    if resourceRestarts[resourceName] then
        local timeSinceLastStop = currentTime - resourceRestarts[resourceName].stopTime
        resourceRestarts[resourceName].restartCount = resourceRestarts[resourceName].restartCount + 1
        resourceRestarts[resourceName].lastRestartTime = currentTime
        resourceRestarts[resourceName].lastRestartDelay = timeSinceLastStop
        
        -- Log restart
        TriggerEvent('spikeguard:resourceRestarted', {
            name = resourceName,
            restart_count = resourceRestarts[resourceName].restartCount,
            delay_ms = timeSinceLastStop
        })
        
        if Config.Debug then
            print(string.format("^3[SpikeGuard]^7 Resource restarted: %s (delay: %dms, count: %d)", 
                resourceName, timeSinceLastStop, resourceRestarts[resourceName].restartCount))
        end
    else
        -- First time seeing this resource
        resourceRestarts[resourceName] = {
            restartCount = 0,
            lastRestartTime = 0,
            lastRestartDelay = 0,
            stopTime = 0
        }
    end
    
    -- Scan for dependencies if we haven't already
    if not resourceDependencies[resourceName] then
        ResourceMonitor.ScanResourceDependencies(resourceName)
    end
end

local function OnResourceStop(resourceName)
    if resourceName == GetCurrentResourceName() then return end
    
    local currentTime = GetGameTimer()
    resourceStates[resourceName] = "stopped"
    
    -- Record stop time for restart detection
    if not resourceRestarts[resourceName] then
        resourceRestarts[resourceName] = {
            restartCount = 0,
            lastRestartTime = 0,
            lastRestartDelay = 0,
            stopTime = currentTime
        }
    else
        resourceRestarts[resourceName].stopTime = currentTime
    end
    
    -- Calculate uptime
    local uptime = 0
    if resourceStartTimes[resourceName] then
        uptime = currentTime - resourceStartTimes[resourceName]
    end
    
    -- Log stop
    TriggerEvent('spikeguard:resourceStopped', {
        name = resourceName,
        uptime_ms = uptime
    })
    
    if Config.Debug then
        print(string.format("^3[SpikeGuard]^7 Resource stopped: %s (uptime: %dms)", 
            resourceName, uptime))
    end
end

-- Resource dependency scanning
function ResourceMonitor.ScanResourceDependencies(resourceName)
    local dependencies = {}
    local i = 0
    
    -- Get all dependencies from manifest
    while true do
        local dependency = GetResourceMetadata(resourceName, "dependency", i)
        if not dependency or dependency == "" then break end
        
        table.insert(dependencies, dependency)
        i = i + 1
    end
    
    resourceDependencies[resourceName] = dependencies
    
    return dependencies
end

-- Resource metrics collection
function ResourceMonitor.CollectResourceMetrics()
    local metrics = {}
    
    for i = 0, GetNumResources() - 1 do
        local resourceName = GetResourceByFindIndex(i)
        if resourceName and GetResourceState(resourceName) == 'started' then
            -- Basic metrics available for all resources
            local resourceMetric = {
                name = resourceName,
                state = GetResourceState(resourceName),
                start_time = resourceStartTimes[resourceName] or 0,
                uptime_ms = resourceStartTimes[resourceName] and (GetGameTimer() - resourceStartTimes[resourceName]) or 0,
                restart_count = resourceRestarts[resourceName] and resourceRestarts[resourceName].restartCount or 0,
                dependencies = resourceDependencies[resourceName] or ResourceMonitor.ScanResourceDependencies(resourceName)
            }
            
            -- Try to get memory usage if possible (implementation-specific)
            local memoryUsage = nil
            pcall(function()
                -- This is just a placeholder - actual implementation would depend on server capabilities
                if GetResourceMetadata and GetResourceMetadata(resourceName, "memory_usage", 0) then
                    memoryUsage = tonumber(GetResourceMetadata(resourceName, "memory_usage", 0))
                end
            end)
            
            if memoryUsage then
                resourceMetric.memory_usage = memoryUsage
            end
            
            metrics[resourceName] = resourceMetric
        end
    end
    
    -- Update internal state
    resourceMetrics = metrics
    lastScanTime = GetGameTimer()
    
    return metrics
end

-- Build a dependency graph for visualization
function ResourceMonitor.BuildDependencyGraph()
    local graph = {
        nodes = {},
        edges = {},
        metadata = {
            generated_at = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            resource_count = 0
        }
    }
    
    -- First pass: add all resources as nodes
    for i = 0, GetNumResources() - 1 do
        local resourceName = GetResourceByFindIndex(i)
        if resourceName then
            table.insert(graph.nodes, {
                id = resourceName,
                label = resourceName,
                state = GetResourceState(resourceName),
                restart_count = resourceRestarts[resourceName] and resourceRestarts[resourceName].restartCount or 0
            })
            
            graph.metadata.resource_count = graph.metadata.resource_count + 1
        end
    end
    
    -- Second pass: add dependency edges
    for resourceName, dependencies in pairs(resourceDependencies) do
        for _, dependency in ipairs(dependencies) do
            table.insert(graph.edges, {
                source = resourceName,
                target = dependency,
                type = "dependency"
            })
        end
    end
    
    return graph
end

-- Export the dependency graph to a file
function ResourceMonitor.ExportDependencyGraph()
    local graph = ResourceMonitor.BuildDependencyGraph()
    local jsonString = json.encode(graph, { indent = true })

    -- Use the shared directory for all graphs
    local sharedDir = Config.Directories and Config.Directories.Shared or (GetResourcePath(GetCurrentResourceName()) .. "/shared/")
    -- Ensure trailing separator
    local sep = string.sub(sharedDir, -1)
    if sep ~= "/" and sep ~= "\\" then
        sharedDir = sharedDir .. "/"
    end

    -- Ensure directory exists
    local function EnsureDirectoryExists(dirPath)
        local success = pcall(function()
            os.execute('mkdir "' .. dirPath .. '" 2>nul') -- Windows
            os.execute('mkdir -p "' .. dirPath .. '" 2>/dev/null') -- Linux
        end)
        return success
    end
    EnsureDirectoryExists(sharedDir)

    -- Create filename with timestamp
    local timestamp = os.date("!%Y%m%d_%H%M%S")
    local filepath = sharedDir .. "dependency_graph_" .. timestamp .. ".json"

    -- Normalize path separators for output (for consistent printing)
    local function normalizePath(path)
        return path:gsub("\\", "/")
    end

    -- Write to file
    local success = pcall(function()
        local file = io.open(filepath, 'w')
        if file then
            file:write(jsonString)
            file:close()
            return true
        end
        return false
    end)

    if success then
        print(string.format("^2[SpikeGuard]^7 Dependency graph exported: %s", normalizePath(filepath)))
        TriggerEvent('spikeguard:dependencyGraphExported', {
            filepath = filepath,
            resource_count = graph.metadata.resource_count,
            edge_count = #graph.edges
        })
        return filepath
    else
        print(string.format("^1[SpikeGuard ERROR]^7 Failed to export dependency graph: %s", normalizePath(filepath)))
        return nil
    end
end

-- Get resource health report
function ResourceMonitor.GetResourceHealthReport()
    local report = {
        timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        total_resources = 0,
        started_resources = 0,
        stopped_resources = 0,
        restarted_resources = 0,
        problematic_resources = {},
    }
    
    -- Count resources by state
    for resourceName, state in pairs(resourceStates) do
        report.total_resources = report.total_resources + 1
        
        if state == "started" then
            report.started_resources = report.started_resources + 1
        elseif state == "stopped" then
            report.stopped_resources = report.stopped_resources + 1
        end
        
        -- Check if resource has been restarted
        if resourceRestarts[resourceName] and resourceRestarts[resourceName].restartCount > 0 then
            report.restarted_resources = report.restarted_resources + 1
            
            -- If restarted multiple times or recently, consider it problematic
            if resourceRestarts[resourceName].restartCount >= 3 or 
               (GetGameTimer() - resourceRestarts[resourceName].lastRestartTime < 300000) then -- 5 minutes
                table.insert(report.problematic_resources, {
                    name = resourceName,
                    restart_count = resourceRestarts[resourceName].restartCount,
                    last_restart_time = resourceRestarts[resourceName].lastRestartTime,
                    last_restart_delay = resourceRestarts[resourceName].lastRestartDelay
                })
            end
        end
    end
    
    return report
end

-- Background monitoring thread
function ResourceMonitor.StartMonitoring()
    -- Register event handlers
    AddEventHandler('onResourceStart', OnResourceStart)
    AddEventHandler('onResourceStop', OnResourceStop)
    
    -- Initial scan of all resources
    CreateThread(function()
        -- Allow system to fully initialize
        Wait(5000)
        
        -- Scan all currently running resources
        print("^2[SpikeGuard]^7 Performing initial resource scan...")
        
        for i = 0, GetNumResources() - 1 do
            local resourceName = GetResourceByFindIndex(i)
            if resourceName and GetResourceState(resourceName) == 'started' then
                resourceStates[resourceName] = "started"
                resourceStartTimes[resourceName] = GetGameTimer()
                ResourceMonitor.ScanResourceDependencies(resourceName)
            end
        end
        
        -- Collect initial metrics
        local metrics = ResourceMonitor.CollectResourceMetrics()
        print(string.format("^2[SpikeGuard]^7 Resource scan complete. Monitoring %d resources", 
            GetNumResources()))
        
        -- Start periodic monitoring
        while true do
            Wait(scanInterval)
            
            -- Collect updated metrics
            ResourceMonitor.CollectResourceMetrics()
            
            -- Check for problematic resources
            local healthReport = ResourceMonitor.GetResourceHealthReport()
            if #healthReport.problematic_resources > 0 then
                print(string.format("^3[SpikeGuard WARNING]^7 Detected %d problematic resources:", 
                    #healthReport.problematic_resources))
                
                for _, resource in ipairs(healthReport.problematic_resources) do
                    print(string.format("  - %s (restarted %d times)", resource.name, resource.restart_count))
                end
                
                -- Log warning
                TriggerEvent('spikeguard:problematicResourcesDetected', healthReport.problematic_resources)
            end
        end
    end)
end

function ResourceMonitor.Initialize()
    print("^2[SpikeGuard]^7 Resource Monitor initializing...")
    ResourceMonitor.StartMonitoring()
    print("^2[SpikeGuard]^7 Resource Monitor initialized")
    
    -- Export dependency graph on startup if enabled
    if Config.Resources and Config.Resources.ExportDependencyGraphOnStartup then
        CreateThread(function()
            Wait(10000) -- Wait for resources to settle
            ResourceMonitor.ExportDependencyGraph()
        end)
    end
end

return ResourceMonitor
