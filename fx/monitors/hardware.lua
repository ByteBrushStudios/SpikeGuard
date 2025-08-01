-- SpikeGuard Hardware Monitoring Module
-- Tracks basic system stats: CPU, memory, disk (best effort, cross-platform)

local HardwareMonitor = {}

-- Internal state
local lastStats = {}
local lastUpdate = 0
local updateInterval = 10000 -- ms

-- Helper: Run a shell command and return output (best effort, non-blocking)
local function runCommand(cmd)
    local handle = io.popen(cmd)
    if not handle then return nil end
    local result = handle:read("*a")
    handle:close()
    return result
end

-- Helper: Parse memory info (platform-specific)
local function getMemoryInfo()
    -- Defensive: check if 'package' is available
    if not package or not package.config then
        return nil
    end
    -- Linux: /proc/meminfo
    if package.config:sub(1,1) == "/" then
        local meminfo = runCommand("cat /proc/meminfo 2>/dev/null")
        if meminfo then
            local total = meminfo:match("MemTotal:%s+(%d+)")
            local free = meminfo:match("MemAvailable:%s+(%d+)")
            if total and free then
                return {
                    total_mb = math.floor(tonumber(total) / 1024),
                    free_mb = math.floor(tonumber(free) / 1024),
                    used_mb = math.floor((tonumber(total) - tonumber(free)) / 1024)
                }
            end
        end
    else
        -- Windows: use wmic (may require permissions)
        local total = runCommand('wmic computersystem get TotalPhysicalMemory /value')
        local free = runCommand('wmic OS get FreePhysicalMemory /value')
        if total and free then
            local t = total:match("TotalPhysicalMemory=(%d+)")
            local f = free:match("FreePhysicalMemory=(%d+)")
            if t and f then
                local total_mb = math.floor(tonumber(t) / 1024 / 1024)
                local free_mb = math.floor(tonumber(f) / 1024)
                return {
                    total_mb = total_mb,
                    free_mb = free_mb,
                    used_mb = total_mb - free_mb
                }
            end
        end
    end
    return nil
end

-- Helper: Parse CPU load (platform-specific, best effort)
local function getCpuLoad()
    if package.config:sub(1,1) == "/" then
        -- Linux: use top
        local load = runCommand("top -bn1 | grep 'Cpu(s)'")
        if load then
            local idle = load:match("(%d+%.%d+) id")
            if idle then
                local usage = 100 - tonumber(idle)
                return { cpu_percent = usage }
            end
        end
    else
        -- Windows: use wmic
        local load = runCommand('wmic cpu get loadpercentage /value')
        if load then
            local percent = load:match("LoadPercentage=(%d+)")
            if percent then
                return { cpu_percent = tonumber(percent) }
            end
        end
    end
    return nil
end

-- Helper: Disk usage (platform-specific, best effort)
local function getDiskUsage()
    if package.config:sub(1,1) == "/" then
        -- Linux: use df
        local df = runCommand("df -m / 2>/dev/null | tail -1")
        if df then
            local total, used, avail = df:match("(%d+)%s+(%d+)%s+(%d+)")
            if total and used and avail then
                return {
                    total_mb = tonumber(total),
                    used_mb = tonumber(used),
                    free_mb = tonumber(avail)
                }
            end
        end
    else
        -- Windows: use wmic
        local drive = runCommand('wmic logicaldisk get size,freespace,caption')
        if drive then
            local caption, free, size = drive:match("([A-Z]:)%s+(%d+)%s+(%d+)")
            if caption and free and size then
                local total_mb = math.floor(tonumber(size) / 1024 / 1024)
                local free_mb = math.floor(tonumber(free) / 1024 / 1024)
                return {
                    drive = caption,
                    total_mb = total_mb,
                    free_mb = free_mb,
                    used_mb = total_mb - free_mb
                }
            end
        end
    end
    return nil
end

-- Main update function
function HardwareMonitor.CollectHardwareStats(force)
    local now = GetGameTimer()
    if not force and (now - lastUpdate < updateInterval) and next(lastStats) then
        return lastStats
    end

    local mem = getMemoryInfo() or {}
    local cpu = getCpuLoad() or {}
    local disk = getDiskUsage() or {}

    lastStats = {
        timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        memory = mem,
        cpu = cpu,
        disk = disk
    }
    lastUpdate = now
    return lastStats
end

function HardwareMonitor.GetHardwareStats()
    return HardwareMonitor.CollectHardwareStats(false)
end

function HardwareMonitor.Initialize()
    print("^2[SpikeGuard]^7 Hardware Monitor initialized")
end

return HardwareMonitor
