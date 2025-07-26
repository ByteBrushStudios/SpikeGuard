-- SpikeGuard Configuration
Config = {}

-- Monitoring Settings
Config.MonitorInterval = 5000 -- 5 seconds in milliseconds
Config.StatusFile = GetResourcePath(GetCurrentResourceName()) .. '/../shared/status.json'
Config.ProfilerDir = GetResourcePath(GetCurrentResourceName()) .. '/../profiler/'

-- Thresholds
Config.Thresholds = {
    HitchWarning = 200, -- ms
    MemoryWarning = 600, -- MB
    CriticalHitch = 500, -- ms
    CriticalMemory = 1000 -- MB
}

-- Profiler Settings
Config.Profiler = {
    AutoDump = true,
    DumpOnHitch = true,
    DumpThreshold = 200 -- ms
}

-- Advanced Settings
Config.Advanced = {
    ConsecutiveHitchThreshold = 3, -- Number of consecutive hitches before escalation
    MemoryCheckInterval = 10, -- Forced garbage collection every N cycles
    MaxLogHistory = 100, -- Maximum number of performance entries to keep in memory
    EnableDetailedMetrics = true -- Collect additional server metrics
}

-- Debug Mode
Config.Debug = false

-- Platform-specific settings
Config.Platform = {
    WindowsProfilerCmd = 'mkdir "%s" 2>nul',
    LinuxProfilerCmd = 'mkdir -p "%s" 2>/dev/null',
    FilePathSeparator = package.config:sub(1,1) -- Auto-detect path separator
}

print("^2[SpikeGuard]^7 Configuration loaded")
print(string.format("^2[SpikeGuard]^7 Resource path: %s", GetResourcePath(GetCurrentResourceName())))
print(string.format("^2[SpikeGuard]^7 Status file: %s", Config.StatusFile))
print(string.format("^2[SpikeGuard]^7 Profiler directory: %s", Config.ProfilerDir))
