-- SpikeGuard File Manager Module
-- Handles all file operations and status file management

local FileManager = {}

-- Utility function to safely write files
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

-- Function to ensure directory exists
local function EnsureDirectoryExists(dirPath)
    local success = pcall(function()
        os.execute('mkdir "' .. dirPath .. '" 2>nul') -- Windows
        os.execute('mkdir -p "' .. dirPath .. '" 2>/dev/null') -- Linux
    end)
    
    -- Try to write a test file to verify directory is writable
    if success then
        local testFile = dirPath .. Config.Platform.FilePathSeparator .. "test_write.tmp"
        local file = io.open(testFile, 'w')
        if file then
            file:write("test")
            file:close()
            os.remove(testFile) -- Clean up test file
            return true
        end
    end
    
    return success
end

-- Main file management functions
function FileManager.WriteStatusFile(statusData)
    -- Add file metadata
    statusData.file_meta = {
        generated_by = "SpikeGuard",
        generated_at = statusData.timestamp,
        format_version = "1.0",
        encoding = "UTF-8"
    }
    
    -- Convert to JSON with indentation
    local jsonString = json.encode(statusData, { indent = true })
    
    -- Ensure shared directory exists
    local sharedDir = string.match(Config.StatusFile, "(.+)/[^/]*$") or string.match(Config.StatusFile, "(.+)\\[^\\]*$") or "shared"
    EnsureDirectoryExists(sharedDir)

    -- Check if file exists before writing (for logging creation)
    local fileExists = false
    local file = io.open(Config.StatusFile, 'r')
    if file then fileExists = true; file:close() end

    -- Write status file
    local success = SafeWriteFile(Config.StatusFile, jsonString)

    if success then
        if Config.Debug then
            print(string.format("^2[SpikeGuard]^7 Status file updated: %s", Config.StatusFile))
        end
        if not fileExists then
            FileManager.WriteLogEntry({
                type = "info",
                timestamp = statusData.timestamp,
                message = "Status file created",
                path = Config.StatusFile
            })
        end
        
        -- Trigger event for successful write
        TriggerEvent('spikeguard:statusFileUpdated', {
            filepath = Config.StatusFile,
            timestamp = statusData.timestamp,
            data_size = string.len(jsonString)
        })
        
        return true
    else
        print(string.format("^1[SpikeGuard ERROR]^7 Failed to write status file: %s", Config.StatusFile))
        
        -- Trigger event for failed write
        TriggerEvent('spikeguard:statusFileError', {
            filepath = Config.StatusFile,
            error = "Write failed"
        })
        
        return false
    end
end

function FileManager.ReadStatusFile()
    local success, content = pcall(function()
        local file = io.open(Config.StatusFile, 'r')
        if file then
            local content = file:read('*a')
            file:close()
            return content
        end
        return nil
    end)
    
    if success and content then
        local parseSuccess, data = pcall(json.decode, content)
        if parseSuccess then
            return data
        else
            print(string.format("^1[SpikeGuard ERROR]^7 Failed to parse status file: %s", Config.StatusFile))
        end
    end
    
    return nil
end

function FileManager.ValidateStatusFile()
    local data = FileManager.ReadStatusFile()
    if not data then
        return false, "File not readable or invalid JSON"
    end
    
    -- Check required fields
    local requiredFields = {
        "memory_mb", "hitch_ms", "players_online", "timestamp", "server_id"
    }
    
    for _, field in ipairs(requiredFields) do
        if data[field] == nil then
            return false, string.format("Missing required field: %s", field)
        end
    end
    
    -- Check data types
    if type(data.memory_mb) ~= "number" then
        return false, "memory_mb must be a number"
    end
    
    if type(data.hitch_ms) ~= "number" then
        return false, "hitch_ms must be a number"
    end
    
    if type(data.players_online) ~= "number" then
        return false, "players_online must be a number"
    end
    
    return true, "Status file is valid"
end

function FileManager.BackupStatusFile()
    local timestamp = os.date("!%Y%m%d_%H%M%S")
    local backupPath = Config.StatusFile .. "." .. timestamp .. ".backup"
    
    local data = FileManager.ReadStatusFile()
    if data then
        local jsonString = json.encode(data, { indent = true })
        local success = SafeWriteFile(backupPath, jsonString)
        
        if success then
            print(string.format("^2[SpikeGuard]^7 Status file backed up: %s", backupPath))
            return backupPath
        end
    end
    
    return nil
end

function FileManager.GetFileStats()
    local stats = {
        status_file = {
            path = Config.StatusFile,
            exists = false,
            readable = false,
            valid = false,
            last_modified = nil,
            size_bytes = 0
        },
        profiler_directory = {
            path = Config.ProfilerDir,
            exists = false,
            writable = false,
            file_count = 0
        }
    }
    
    -- Check status file
    pcall(function()
        local file = io.open(Config.StatusFile, 'r')
        if file then
            stats.status_file.exists = true
            stats.status_file.readable = true
            local content = file:read('*a')
            stats.status_file.size_bytes = string.len(content)
            file:close()
            
            -- Try to parse JSON
            local parseSuccess = pcall(json.decode, content)
            stats.status_file.valid = parseSuccess
        end
    end)
    
    -- Check profiler directory
    pcall(function()
        -- Try to create a test file to check writability
        local testFile = Config.ProfilerDir .. "test_write.tmp"
        local file = io.open(testFile, 'w')
        if file then
            file:write("test")
            file:close()
            stats.profiler_directory.exists = true
            stats.profiler_directory.writable = true
            
            -- Clean up test file
            os.remove(testFile)
        end
    end)
    
    return stats
end

function FileManager.CleanupOldFiles(maxAge)
    -- Log suggestion since we can't directly enumerate files
    print(string.format("^3[SpikeGuard]^7 Cleanup suggestion: Remove files older than %d days", maxAge or 30))
    print(string.format("^3[SpikeGuard]^7 Directories to check:"))
    print(string.format("^3[SpikeGuard]^7   - Status: %s", Config.StatusFile))
    print(string.format("^3[SpikeGuard]^7   - Profiler: %s", Config.ProfilerDir))
    
    -- For Windows/Linux, suggest commands
    print("^3[SpikeGuard]^7 Manual cleanup commands:")
    print(string.format("^3[SpikeGuard]^7   Windows: forfiles /p \"%s\" /m *.json /d -%d /c \"cmd /c del @path\"", Config.ProfilerDir, maxAge or 30))
    print(string.format("^3[SpikeGuard]^7   Linux: find \"%s\" -name \"*.json\" -mtime +%d -delete", Config.ProfilerDir, maxAge or 30))
end

function FileManager.CreateDirectoryStructure()
    local directories = {
        Config.Directories.Shared,
        Config.Directories.Profiler,
        Config.Directories.Logs
    }
    
    local created = 0
    local failures = {}
    
    for _, dir in ipairs(directories) do
        if EnsureDirectoryExists(dir) then
            created = created + 1
            if Config.Debug then
                print(string.format("^2[SpikeGuard]^7 Directory created/verified: %s", dir))
            end
        else
            table.insert(failures, dir)
            print(string.format("^1[SpikeGuard ERROR]^7 Failed to create/verify directory: %s", dir))
        end
    end
    
    if #failures > 0 then
        print("^1[SpikeGuard WARNING]^7 Some directories could not be created or accessed:")
        for _, dir in ipairs(failures) do
            print(string.format("  - %s", dir))
        end
        print("^1[SpikeGuard WARNING]^7 Functionality may be limited. Check permissions and path validity.")
    end
    
    return created, failures
end

function FileManager.Initialize()
    print("^2[SpikeGuard]^7 File Manager initializing...")
    
    -- Create directory structure
    local dirsCreated, failures = FileManager.CreateDirectoryStructure()
    print(string.format("^2[SpikeGuard]^7 Directory structure verified (%d paths created/checked)", dirsCreated))
    
    -- Add an initial log entry
    FileManager.WriteLogEntry({
        type = "info",
        message = "SpikeGuard File Manager initialized",
        timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        details = {
            directories_checked = dirsCreated,
            directory_failures = #failures
        }
    })
    
    -- Validate paths
    local stats = FileManager.GetFileStats()
    if not stats.profiler_directory.writable then
        print(string.format("^1[SpikeGuard WARNING]^7 Profiler directory may not be writable: %s", Config.ProfilerDir))
    end
    
    print(string.format("^2[SpikeGuard]^7 Status file path: %s", Config.StatusFile))
    print(string.format("^2[SpikeGuard]^7 Profiler directory: %s", Config.ProfilerDir))
    print(string.format("^2[SpikeGuard]^7 Logs directory: %s", Config.LogsDir))
end

-- Add a new function to write log entries
function FileManager.WriteLogEntry(logData)
    -- Ensure logs directory exists
    EnsureDirectoryExists(Config.LogsDir)
    
    -- Format timestamp if not provided
    if not logData.timestamp then
        logData.timestamp = os.date(Config.LogFormat.TimeFormat)
    end
    
    -- Add version info
    if not logData.version then
        logData.version = GetResourceMetadata(GetCurrentResourceName(), "version", 0) or "unknown"
    end
    
    -- Create log filename with date
    local dateStr = os.date(Config.LogFormat.DateFormat)
    local logFilename = Config.LogsDir .. Config.LogFormat.Prefix .. dateStr .. Config.LogFormat.Extension
    
    -- Format log entry
    -- Format depends on the structure you expect in your logs
    local logEntry
    
    if type(logData) == "string" then
        -- Simple string log
        logEntry = string.format("[%s] %s\n", os.date(Config.LogFormat.TimeFormat), logData)
    else
        -- Structured log as JSON
        local jsonData = json.encode(logData)
        logEntry = jsonData .. "\n"
    end
    
    -- Try to append to log file
    local success = pcall(function()
        local file = io.open(logFilename, 'a+')
        if file then
            file:write(logEntry)
            file:close()
            return true
        end
        return false
    end)
    
    if Config.Debug and success then
        print(string.format("^2[SpikeGuard]^7 Log entry written to %s", logFilename))
    end
    
    return success
end

return FileManager
