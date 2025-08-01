-- SpikeGuard Configuration
Config = {}

-- Platform-specific settings - define this function first
local function detectPathSeparator()
    -- Try to detect Windows vs Linux
    local osEnv = os.getenv("OS")
    if osEnv and osEnv:match("Windows") then
        return "\\"
    else
        return "/"
    end
end

-- Monitoring Settings
local resourcePath = GetResourcePath(GetCurrentResourceName())
local pathSep = detectPathSeparator()

Config.MonitorInterval = 5000 -- 5 seconds in milliseconds
Config.StatusFile = resourcePath .. pathSep .. 'shared' .. pathSep .. 'status.json'
Config.ProfilerDir = resourcePath .. pathSep .. 'profiler' .. pathSep
Config.LogsDir = resourcePath .. pathSep .. 'logs' .. pathSep

-- The status file and log file are updated every monitoring cycle for consistency

-- Thresholds
Config.Thresholds = {
    HitchWarning = 200, -- ms
    MemoryWarning = 600, -- MB
    CriticalHitch = 1000, -- ms
    CriticalMemory = 1000 -- MB
}

-- Profiler Settings
Config.Profiler = {
    AutoDump = true,
    DumpOnHitch = true,
    DumpThreshold = 200 -- ms
}

-- Resource Monitoring Settings
Config.Resources = {
    MonitorInterval = 60000, -- 1 minute
    ExportDependencyGraphOnStartup = true,
    ResourcesDir = resourcePath .. pathSep .. 'resources' .. pathSep,
    MaxRestartWarningCount = 3,
    TrackResourceMemory = true,
}

-- Enhanced Profiler Settings
Config.Profiler.AutoAnalyzeDumps = true

Config.Profiler.ScheduledDumps = {
    Hourly = true,
    LowPlayerCount = false,
    LowPlayerThreshold = 5,
    HighMemory = true,
    MemoryThreshold = 800
}

-- Advanced Settings
Config.Advanced = {
    ConsecutiveHitchThreshold = 3, -- Number of consecutive hitches before escalation
    MemoryCheckInterval = 10, -- Forced garbage collection every N cycles
    MaxLogHistory = 100, -- Maximum number of performance entries to keep in memory
    EnableDetailedMetrics = true, -- Collect additional server metrics
    LoggingInterval = 60000 -- Log entry writing interval (1 minute)
}

-- Debug Mode
Config.Debug = false

Config.Platform = {
    WindowsProfilerCmd = 'mkdir "%s" 2>nul',
    LinuxProfilerCmd = 'mkdir -p "%s" 2>/dev/null',
    FilePathSeparator = pathSep
}

-- Make these directories available for other modules
Config.Directories = {
    Resource = resourcePath,
    Shared = resourcePath .. pathSep .. 'shared',
    Profiler = Config.ProfilerDir,
    Logs = Config.LogsDir,
    Resources = Config.Resources.ResourcesDir
}

-- Log format configuration
Config.LogFormat = {
    Extension = ".log",
    DateFormat = "!%Y-%m-%d",
    TimeFormat = "!%Y-%m-%dT%H:%M:%SZ",
    Prefix = "spikeguard-"
}

print("^2[SpikeGuard]^7 Configuration loaded")
print(string.format("^2[SpikeGuard]^7 Resource path: %s", resourcePath))
print(string.format("^2[SpikeGuard]^7 Status file: %s", Config.StatusFile))
print(string.format("^2[SpikeGuard]^7 Profiler directory: %s", Config.ProfilerDir))
print(string.format("^2[SpikeGuard]^7 Logs directory: %s", Config.LogsDir))
